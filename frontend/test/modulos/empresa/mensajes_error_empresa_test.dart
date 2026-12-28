import 'package:busveeret_app/modulos/empresa/dominio/mensajes_error_empresa.dart';
import 'package:busveeret_app/nucleo/red/cliente_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<String> _mensaje(int estado, String cuerpo) async {
  final cliente = ClienteApi(
    urlBase: 'http://prueba',
    clienteHttp: MockClient(
      (_) async => http.Response.bytes(cuerpo.codeUnits, estado),
    ),
  );
  try {
    await cliente.obtener('/x');
  } on ExcepcionApi catch (e) {
    return e.mensajeClaro;
  }
  throw StateError('Debía fallar');
}

void main() {
  test('explica los errores tal como los envía el backend', () async {
    expect(
      await _mensaje(409, '{"codigo":"OTP_REENVIO_LIMITADO"}'),
      contains('Espera 30 segundos'),
    );
    expect(
      await _mensaje(422, '{"detail":[{"type":"missing","loc":["body"]}]}'),
      'Hay un dato que no se pudo aceptar. Revisa los campos.',
    );
    expect(
      await _mensaje(401, '{"codigo":"TOKEN_EXPIRADO","detalle":"El token"}'),
      contains('Tu sesión venció'),
    );
    expect(await _mensaje(500, ''), contains('El servidor tuvo un problema'));
  });

  test('respeta un mensaje que ya viene explicado', () async {
    expect(
      await _mensaje(409, '{"codigo":"NIT_DUPLICADO","detalle":"Ya existe"}'),
      'Ya existe',
    );
  });
}
