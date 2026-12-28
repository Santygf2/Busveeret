import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/empresa/datos/canal/canal_tablero_flota.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_monitoreo_empresa.dart';
import 'package:busveeret_app/modulos/empresa/dominio/eventos_flota.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _posicion({
  String viaje = 'viaje-e21-01',
  double velocidad = 51,
  DateTime? momento,
}) => {
  'tipo': 'posicion_bus',
  'viaje_id': viaje,
  'latitud': 3.43,
  'longitud': -76.534,
  'velocidad_kmh': velocidad,
  'rumbo_grados': 180,
  'timestamp': (momento ?? DateTime.now().add(const Duration(minutes: 1)))
      .toUtc()
      .toIso8601String(),
};

class _MonitoreoConCanal implements RepositorioMonitoreoEmpresa {
  final flota = RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero);
  final eventos = StreamController<EventoFlota>();
  int consultas = 0;

  @override
  Future<TableroFlota> obtenerTablero() {
    consultas++;
    return flota.obtenerTableroFlota();
  }

  @override
  Stream<EventoFlota> escucharEventos() => eventos.stream;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Eventos de la flota', () {
    test('mueve el bus del viaje e ignora mensajes atrasados', () async {
      final tablero = await RepositorioFlotaBusSimulado(
        retardoSimulado: Duration.zero,
      ).obtenerTableroFlota();

      final nuevo = EventoFlota.desdeJson(_posicion())! as PosicionBus;
      final movido = nuevo.aplicarA(tablero)!;
      expect(movido.viajesActivos.first.velocidadKmh, 51);
      expect(movido.viajesActivos.first.conductorId, 'cb-001');
      expect(movido.viajesActivos, hasLength(2));

      final atrasado =
          EventoFlota.desdeJson(
                _posicion(velocidad: 5, momento: DateTime(2020)),
              )!
              as PosicionBus;
      expect(atrasado.aplicarA(movido)!.viajesActivos.first.velocidadKmh, 51);

      final otro =
          EventoFlota.desdeJson(_posicion(viaje: 'recien'))! as PosicionBus;
      expect(otro.aplicarA(tablero), isNull);
    });

    test('descarta tipos desconocidos y posiciones incompletas', () {
      expect(EventoFlota.desdeJson({'tipo': 'otro'}), isNull);
      expect(EventoFlota.desdeJson({'tipo': 'posicion_bus'}), isNull);
    });
  });

  group('Canal en vivo', () {
    test('arma la dirección del backend con el token', () {
      expect(
        CanalTableroFlota.direccion('http://127.0.0.1:8002', 'a.b').toString(),
        'ws://127.0.0.1:8002/flota/tablero/ws?token=a.b',
      );
      expect(
        CanalTableroFlota.direccion('https://api.test/bus/', 't').toString(),
        'wss://api.test/bus/flota/tablero/ws?token=t',
      );
    });

    test('recibe eventos de un servidor real y se reconecta', () async {
      final previo = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = previo);

      final servidor = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => servidor.close(force: true));
      final tokens = <String?>[];
      servidor.listen((peticion) async {
        tokens.add(peticion.uri.queryParameters['token']);
        final ws = await WebSocketTransformer.upgrade(peticion);
        ws.add('esto no es json');
        ws.add(jsonEncode(_posicion()));
        await ws.close();
      });

      final eventos = await CanalTableroFlota(
        urlBase: 'http://127.0.0.1:${servidor.port}',
        obtenerToken: () => 'jwt',
        esperaInicial: const Duration(milliseconds: 10),
      ).escuchar().take(5).toList();

      expect(eventos.map((e) => e.runtimeType), [
        CanalAbierto,
        PosicionBus,
        CanalCerrado,
        CanalAbierto,
        PosicionBus,
      ]);
      expect(tokens.take(2), ['jwt', 'jwt']);
    });

    test('no intenta conectar sin sesión y deja de insistir al cerrar', () {
      return Future(() async {
        var intentos = 0;
        String? token;
        final canal = CanalTableroFlota(
          urlBase: 'http://x',
          obtenerToken: () => token,
          esperaInicial: const Duration(milliseconds: 5),
          esperaMaxima: const Duration(milliseconds: 5),
          conectar: (_) async {
            intentos++;
            throw StateError('caído');
          },
        );
        final sub = canal.escuchar().listen((_) {});
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(intentos, 0);

        token = 'jwt';
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(intentos, greaterThan(1));

        await sub.cancel();
        final alCerrar = intentos;
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(intentos, alCerrar);
      });
    });
  });

  testWidgets('el panel usa el canal y vuelve a consultar si se cae', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final monitoreo = _MonitoreoConCanal();
    addTearDown(monitoreo.eventos.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          proveedorRepositorioFlotaBus.overrideWithValue(monitoreo.flota),
          proveedorRepositorioMonitoreoEmpresa.overrideWithValue(monitoreo),
        ],
        child: MaterialApp(
          theme: TemaBusveeret.cabinaOscura,
          home: const PantallaDashboardEmpresa(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jairo Ramírez'));
    await tester.pumpAndSettle();
    expect(find.text('34 km/h'), findsOneWidget);

    monitoreo.eventos.add(const CanalAbierto());
    await tester.pumpAndSettle();
    final conCanal = monitoreo.consultas;

    monitoreo.eventos.add(EventoFlota.desdeJson(_posicion())!);
    await tester.pumpAndSettle();
    expect(find.text('51 km/h'), findsOneWidget);

    await tester.pump(RepositorioMonitoreoEmpresa.intervalo);
    expect(monitoreo.consultas, conCanal);

    monitoreo.eventos.add(const CanalCerrado());
    await tester.pump();
    await tester.pump(RepositorioMonitoreoEmpresa.intervalo);
    expect(monitoreo.consultas, conCanal + 1);
    await tester.pumpAndSettle();
  });
}
