import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_monitoreo_empresa.dart';
import 'package:busveeret_app/modulos/empresa/dominio/geometria_ruta.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/ficha_bus_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/mapa_flota_empresa.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

const _linea = [
  CoordenadaGeo(latitud: 3.40, longitud: -76.53),
  CoordenadaGeo(latitud: 3.42, longitud: -76.53),
];

Future<void> _abrirPanel(WidgetTester tester) async {
  tester.view.physicalSize = const Size(430, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        proveedorRepositorioFlotaBus.overrideWithValue(
          RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
        ),
      ],
      child: MaterialApp(
        theme: TemaBusveeret.cabinaOscura,
        home: const PantallaDashboardEmpresa(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Geometría de ruta', () {
    test('ubica un punto por distancia y lo vuelve a proyectar', () {
      final largo = GeometriaRuta.longitudMetros(_linea);
      expect(largo, closeTo(2224, 10));

      final mitad = GeometriaRuta.puntoA(_linea, largo / 2);
      expect(mitad.punto.latitud, closeTo(3.41, 0.0001));
      expect(GeometriaRuta.puntoCardinal(mitad.rumboGrados), 'Norte');
      expect(
        GeometriaRuta.proyectar(mitad.punto, _linea),
        closeTo(largo / 2, 1),
      );
    });

    test('encuentra la próxima parada por delante del bus', () {
      const paradas = [
        ParadaBus(nombre: 'Inicio', latitud: 3.40, longitud: -76.53, orden: 1),
        ParadaBus(nombre: 'Medio', latitud: 3.41, longitud: -76.53, orden: 2),
        ParadaBus(nombre: 'Final', latitud: 3.42, longitud: -76.53, orden: 3),
      ];
      final proxima = GeometriaRuta.proximaParada(
        const CoordenadaGeo(latitud: 3.405, longitud: -76.53),
        _linea,
        paradas,
      );
      expect(proxima?.parada.nombre, 'Medio');
      expect(proxima?.metros, closeTo(556, 10));

      expect(GeometriaRuta.proximaParada(_linea.last, _linea, paradas), isNull);

      const bus = CoordenadaGeo(latitud: 3.405, longitud: -76.53);
      expect(GeometriaRuta.vaDeVuelta(bus, 10, _linea), isFalse);
      expect(GeometriaRuta.vaDeVuelta(bus, 185, _linea), isTrue);
      final deVuelta = GeometriaRuta.proximaParada(
        bus,
        _linea,
        paradas,
        deVuelta: true,
      );
      expect(deVuelta?.parada.nombre, 'Inicio');
    });

    testWidgets('la ficha muestra las horas UTC en la hora del celular', (
      tester,
    ) async {
      final inicio = DateTime.utc(2026, 12, 23, 18, 32);
      final local = inicio.toLocal();
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaBusveeret.cabinaOscura,
          home: Scaffold(
            body: FichaBusEmpresa(
              viaje: ViajeBusActivo(
                id: 'v',
                rutaId: 'r',
                empresaId: 'e',
                conductorId: 'c',
                latitud: 3.4,
                longitud: -76.53,
                velocidadKmh: 20,
                rumboGrados: 0,
                estado: 'en_curso',
                iniciadoEn: inicio,
                finTurnoEn: inicio.add(const Duration(hours: 2)),
                ultimaActualizacion: inicio,
              ),
              ahora: inicio.add(const Duration(minutes: 5)),
              alCerrar: () {},
            ),
          ),
        ),
      );
      final hora = '${local.hour.toString().padLeft(2, '0')}:32';
      expect(find.text('$hora · 5 min'), findsOneWidget);
    });

    test('nombra los rumbos en español y el código de la ruta', () {
      expect(GeometriaRuta.puntoCardinal(185), 'Sur');
      expect(GeometriaRuta.puntoCardinal(225), 'Suroccidente');
      expect(GeometriaRuta.puntoCardinal(350), 'Norte');
      expect(EtiquetasFlota.codigoRuta('Ruta E21 - Norte Sur'), 'E21');
      expect(EtiquetasFlota.codigoRuta('Ruta Calipso'), 'Cali');
    });
  });

  group('Monitoreo simulado', () {
    test('hace avanzar cada bus sobre su ruta según su velocidad', () async {
      var reloj = DateTime(2026, 12, 22, 8);
      final monitoreo = RepositorioMonitoreoEmpresaSimulado(
        flota: RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
        reloj: () => reloj,
      );

      final antes = await monitoreo.obtenerTablero();
      reloj = reloj.add(const Duration(minutes: 1));
      final despues = await monitoreo.obtenerTablero();

      final a = antes.viajesActivos.firstWhere((v) => v.id == 'viaje-e21-01');
      final b = despues.viajesActivos.firstWhere((v) => v.id == 'viaje-e21-01');
      final metros = GeometriaRuta.metrosEntre(
        CoordenadaGeo(latitud: a.latitud, longitud: a.longitud),
        CoordenadaGeo(latitud: b.latitud, longitud: b.longitud),
      );
      // 34 km/h durante 60 s ≈ 567 m sobre la ruta.
      expect(metros, closeTo(567, 60));
      expect(b.ultimaActualizacion, reloj);
      expect(despues.conductoresEnRuta, antes.conductoresEnRuta);
    });
  });

  group('Panel Empresa · Mapa vivo', () {
    testWidgets('abre la ficha del bus desde la lista y la cierra', (
      tester,
    ) async {
      await _abrirPanel(tester);

      expect(find.byType(MapaFlotaEmpresa), findsOneWidget);
      expect(find.text('Buses en ruta (2)'), findsOneWidget);
      expect(find.byType(FichaBusEmpresa), findsNothing);

      await tester.tap(find.text('Jairo Ramírez'));
      await tester.pumpAndSettle();

      expect(find.byType(FichaBusEmpresa), findsOneWidget);
      expect(find.text('Jairo Ramírez · C.C. 1020304050'), findsOneWidget);
      expect(find.text('Transmitiendo'), findsOneWidget);
      expect(find.text('34 km/h'), findsOneWidget);
      expect(find.textContaining('Estación Universidades'), findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar ficha'));
      await tester.pumpAndSettle();
      expect(find.byType(FichaBusEmpresa), findsNothing);
    });

    testWidgets('se actualiza solo cada pocos segundos', (tester) async {
      await _abrirPanel(tester);
      expect(find.textContaining('En vivo · actualizado'), findsOneWidget);

      await tester.pump(RepositorioMonitoreoEmpresa.intervalo);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('En vivo · actualizado hace 0 s'),
        findsOneWidget,
      );
    });

    testWidgets('marca en ámbar un turno que termina pronto', (tester) async {
      final ahora = DateTime(2026, 12, 22, 13, 40);
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaBusveeret.cabinaOscura,
          home: Scaffold(
            body: FichaBusEmpresa(
              viaje: ViajeBusActivo(
                id: 'v1',
                rutaId: 'r1',
                empresaId: 'e1',
                conductorId: 'c1',
                latitud: 3.405,
                longitud: -76.53,
                velocidadKmh: 20,
                rumboGrados: 0,
                estado: 'en_curso',
                iniciadoEn: ahora.subtract(const Duration(hours: 2)),
                finTurnoEn: ahora.add(const Duration(minutes: 20)),
                ultimaActualizacion: ahora.subtract(const Duration(minutes: 3)),
              ),
              ahora: ahora,
              alCerrar: () {},
            ),
          ),
        ),
      );

      expect(find.text('14:00 · en 20 min'), findsOneWidget);
      expect(find.text('Sin señal'), findsOneWidget);
      expect(find.text('hace 3 min'), findsOneWidget);
      expect(find.text('Ruta no encontrada'), findsOneWidget);
      expect(find.text('Sin datos de recorrido'), findsOneWidget);
    });
  });
}
