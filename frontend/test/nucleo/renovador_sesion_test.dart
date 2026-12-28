import 'dart:async';
import 'dart:convert';

import 'package:busveeret_app/nucleo/almacenamiento/almacen_sesion.dart';
import 'package:busveeret_app/nucleo/red/cliente_api.dart';
import 'package:busveeret_app/nucleo/red/renovador_sesion.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Servidor falso que solo acepta el token de acceso `nuevo`.
class _Escenario {
  _Escenario({Future<http.Response> Function()? refrescar}) {
    renovador = RenovadorSesion(
      almacen: almacen,
      clienteApi: ClienteApi(
        urlBase: 'http://auth',
        clienteHttp: MockClient((solicitud) async {
          renovaciones++;
          expect(jsonDecode(solicitud.body), {'token_refresco': 'refresco'});
          expect(solicitud.headers, isNot(contains('Authorization')));
          await Future<void>.delayed(const Duration(milliseconds: 5));
          return refrescar?.call() ??
              http.Response(
                '{"token_acceso":"nuevo","token_refresco":"refresco2"}',
                200,
              );
        }),
      ),
      alVencer: () => vencimientos++,
    );
    cliente = ClienteApi(
      urlBase: 'http://flota',
      obtenerTokenAcceso: () => almacen.tokenAcceso,
      renovarSesion: renovador.renovar,
      clienteHttp: MockClient((solicitud) async {
        solicitudes++;
        final valido = solicitud.headers['Authorization'] == 'Bearer nuevo';
        return valido
            ? http.Response('{"ok":true}', 200)
            : http.Response('{"codigo":"TOKEN_EXPIRADO"}', 401);
      }),
    );
  }

  final almacen = AlmacenSesionMemoria();
  late final RenovadorSesion renovador;
  late final ClienteApi cliente;
  int renovaciones = 0;
  int solicitudes = 0;
  int vencimientos = 0;

  Future<void> conSesionVencida() => almacen.guardarTokens(
    tokenAcceso: 'viejo',
    tokenRefresco: 'refresco',
  );
}

void main() {
  test('renueva el token y repite la solicitud sin que se note', () async {
    final e = _Escenario();
    await e.conSesionVencida();

    expect(await e.cliente.obtener('/tablero'), {'ok': true});
    expect(e.almacen.tokenAcceso, 'nuevo');
    expect(e.almacen.tokenRefresco, 'refresco2');
    expect(e.solicitudes, 2);
  });

  test('varias solicitudes a la vez comparten una sola renovación', () async {
    final e = _Escenario();
    await e.conSesionVencida();

    await Future.wait([
      e.cliente.obtener('/a'),
      e.cliente.enviarPost('/b', cuerpo: {'x': 1}),
      e.cliente.obtener('/c'),
    ]);
    expect(e.renovaciones, 1);
  });

  test('si el refresco venció avisa una vez y muestra el error', () async {
    final e = _Escenario(refrescar: () async => http.Response('{}', 401));
    await e.conSesionVencida();

    await expectLater(
      e.cliente.obtener('/a'),
      throwsA(isA<ExcepcionApi>().having((x) => x.codigoEstado, 'código', 401)),
    );
    expect(e.vencimientos, 1);
    expect(e.solicitudes, 1);
  });

  test('sin red al renovar conserva la sesión', () async {
    final e = _Escenario(refrescar: () => throw http.ClientException('sin red'));
    await e.conSesionVencida();

    await expectLater(e.cliente.obtener('/a'), throwsA(isA<ExcepcionApi>()));
    expect(e.vencimientos, 0);
    expect(e.almacen.tokenRefresco, 'refresco');
  });

  test('cerrar sesión durante la renovación no la revive', () async {
    final e = _Escenario();
    await e.conSesionVencida();

    final pendiente = e.cliente.obtener('/a');
    unawaited(pendiente.then((_) {}, onError: (_) {}));
    while (e.renovaciones == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    await e.almacen.limpiar();

    await expectLater(pendiente, throwsA(isA<ExcepcionApi>()));
    expect(e.almacen.tokenAcceso, isNull);
  });

  test('iniciar sesión con clave errada no intenta renovar', () async {
    final e = _Escenario();
    await e.conSesionVencida();

    await expectLater(
      e.cliente.enviarPost('/iniciar-sesion', incluirAutorizacion: false),
      throwsA(isA<ExcepcionApi>()),
    );
    expect(e.renovaciones, 0);
  });

  group('almacén seguro', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('recupera la sesión al volver a abrir la app', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final antes = AlmacenSesionSegura();
      await antes.cargar();
      await antes.guardarTokens(tokenAcceso: 'a', tokenRefresco: 'r');
      await antes.guardarDatosSesion('{}');

      final despues = AlmacenSesionSegura();
      await despues.cargar();
      expect(despues.tokenAcceso, 'a');
      expect(despues.tokenRefresco, 'r');
      expect(despues.datosSesion, '{}');

      unawaited(despues.guardarTokens(tokenAcceso: 'b', tokenRefresco: 'r'));
      await despues.limpiar();
      final ultimo = AlmacenSesionSegura();
      await ultimo.cargar();
      expect(ultimo.tokenAcceso, isNull);
    });

    test('un contenido dañado se descarta sin fallar', () async {
      FlutterSecureStorage.setMockInitialValues({
        AlmacenSesionSegura.clave: 'no es json',
      });
      final almacen = AlmacenSesionSegura();
      await almacen.cargar();
      expect(almacen.tokenAcceso, isNull);
    });
  });
}
