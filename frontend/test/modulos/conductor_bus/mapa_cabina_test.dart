import 'dart:convert';

import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/conductor_bus/estado/progreso_paradas.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/mapa/camara_cabina.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/mapa/capa_calles_cabina.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/mapa/datos_mapa_cabina.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/mapa/dibujo_mapa_cabina.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/mapa/estilo_mapa_cabina.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/mapa/mapa_cabina.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _trazado = [
  CoordenadaGeo(latitud: 3.50, longitud: -76.50),
  CoordenadaGeo(latitud: 3.45, longitud: -76.50),
  CoordenadaGeo(latitud: 3.40, longitud: -76.50),
];

const _paradas = [
  ParadaBus(
    id: 'p1',
    nombre: 'Menga',
    latitud: 3.50,
    longitud: -76.50,
    orden: 1,
  ),
  ParadaBus(
    id: 'p2',
    nombre: 'Universidades',
    latitud: 3.40,
    longitud: -76.50,
    orden: 2,
  ),
];

CoordenadaGeo _en(double latitud) =>
    CoordenadaGeo(latitud: latitud, longitud: -76.50);

void main() {
  group('Recorrido sobre el trazado', () {
    test('separa lo recorrido de lo que falta justo en el bus', () {
      final partido = RecorridoPartido.calcular(
        trazado: _trazado,
        posicionBus: _en(3.47),
      );
      expect(partido.hecho.length, 2);
      expect(partido.hecho.last.latitud, closeTo(3.47, 1e-6));
      expect(partido.pendiente.first.latitud, closeTo(3.47, 1e-6));
      expect(partido.pendiente.length, 3);
    });

    test('al final de la ruta no queda nada pendiente', () {
      final partido = RecorridoPartido.calcular(
        trazado: _trazado,
        posicionBus: _en(3.39),
      );
      expect(
        partido.pendiente.map((p) => p.latitud).toSet().length,
        lessThanOrEqualTo(1),
      );
    });

    test('una ruta sin trazado no falla', () {
      final partido = RecorridoPartido.calcular(
        trazado: const [],
        posicionBus: _en(3.47),
      );
      expect(partido.hecho, isEmpty);
      expect(partido.pendiente, isEmpty);
    });

    test('dice a cuánto está la próxima parada', () {
      final datos = DatosMapaCabina(
        trazado: _trazado,
        paradas: _paradas,
        posicionBus: _en(3.44),
        rumboGrados: 180,
      );
      expect(datos.textoProximaParada, 'Universidades · a 4,4 km');
      expect(DatosMapaCabina.formatearDistancia(347), '350 m');
    });
  });

  group('Zona del mapa', () {
    DatosMapaCabina datos(double latitudBus) => DatosMapaCabina(
      trazado: _trazado,
      paradas: _paradas,
      posicionBus: _en(latitudBus),
      rumboGrados: 0,
    );

    test('se queda en la ruta y sus alrededores, no en otras ciudades', () {
      final zona = datos(3.47).zonaRuta;
      expect(zona.norte, closeTo(3.527, 1e-6));
      expect(zona.sur, closeTo(3.373, 1e-6));
      // No deja alejarse hasta ver el país.
      expect(zona.zoomMinimo, greaterThan(8));
    });

    test('no cambia mientras el bus va por la ruta', () {
      expect(datos(3.47).zonaRuta.sur, datos(3.41).zonaRuta.sur);
    });

    test('crece si el bus se sale, para no perderlo de vista', () {
      expect(datos(3.30).zonaRuta.sur, 3.30);
    });
  });

  group('Cámara', () {
    test('en conducción se inclina, gira y mira hacia adelante', () {
      final camara = CamaraCabina.conduccion(
        posicionBus: _en(3.47),
        rumboGrados: 180,
        alto: 400,
      );
      expect(camara.inclinacion, CamaraCabina.inclinacionConduccion);
      expect(camara.giro, 180);
      // Va hacia el sur: el centro queda un poco más al sur que el bus.
      expect(camara.centro.latitud, inExclusiveRange(3.466, 3.47));
      expect(camara.centro.longitud, closeTo(-76.50, 1e-9));
    });

    test('desde arriba queda recta sobre el bus', () {
      final camara = CamaraCabina.desdeArriba(_en(3.47));
      expect(camara.inclinacion, 0);
      expect(camara.giro, 0);
      expect(camara.centro.latitud, 3.47);
    });

    test('la ruta completa cabe y no queda inclinada', () {
      final camara = CamaraCabina.rutaCompleta(
        puntos: _trazado,
        tamano: const Size(400, 600),
        margen: const EdgeInsets.symmetric(vertical: 50),
      );
      // 0,1 grados de latitud en 500 puntos de alto.
      expect(camara.zoom, closeTo(11.78, 0.05));
      expect(camara.centro.latitud, closeTo(3.45, 1e-3));
      expect(camara.inclinacion, 0);
    });

    test('gira por el lado más corto', () {
      expect(girarHacia(350, 10, 0.5) % 360, closeTo(0, 1e-9));
      expect(girarHacia(10, 350, 1), closeTo(350, 1e-9));
      expect(girarHacia(90, 180, 0.5), closeTo(135, 1e-9));
    });
  });

  test('el estilo del mapa es JSON válido y tiene la capa de textos', () {
    final estilo = jsonDecode(EstiloMapaCabina.json) as Map<String, dynamic>;
    final ids = [for (final c in estilo['layers'] as List) (c as Map)['id']];
    expect(ids, contains(EstiloMapaCabina.primeraCapaTextos));
    expect(ids.toSet().length, ids.length);
  });

  group('Mapa de la cabina', () {
    Future<void> montar(
      WidgetTester tester, {
      double latitud = 3.47,
      List<CoordenadaGeo> trazado = _trazado,
      List<ParadaBus> paradas = _paradas,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          theme: TemaBusveeret.cabinaOscura,
          home: Scaffold(
            body: SingleChildScrollView(
              child: MapaCabina(
                trazado: trazado,
                paradas: paradas,
                posicionBus: _en(latitud),
                rumboGrados: 185,
              ),
            ),
          ),
        ),
      );
    }

    PintorCroquisRuta croquis(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<PintorCroquisRuta>()
        .single;

    testWidgets('sin calles muestra el croquis y la próxima parada', (
      tester,
    ) async {
      await montar(tester);
      expect(CapaCallesCabina.disponible, isFalse);
      expect(croquis(tester).datos.paradas, hasLength(2));
      expect(find.textContaining('Universidades · a'), findsOneWidget);
      expect(find.byTooltip('Ver toda la ruta'), findsNothing);
    });

    testWidgets('el bus se desliza hasta su nueva posición', (tester) async {
      await montar(tester);
      await montar(tester, latitud: 3.45);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final aMitad = croquis(tester).datos.posicionBus.latitud;
      expect(aMitad, inExclusiveRange(3.45, 3.47));

      await tester.pumpAndSettle();
      expect(croquis(tester).datos.posicionBus.latitud, closeTo(3.45, 1e-9));
    });

    testWidgets('se puede ampliar y reducir', (tester) async {
      await montar(tester);
      final antes = tester.getSize(find.byType(MapaCabina)).height;
      await tester.tap(find.byTooltip('Ampliar mapa'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(MapaCabina)).height,
        greaterThan(antes),
      );
      await tester.tap(find.byTooltip('Reducir mapa'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MapaCabina)).height, antes);
    });

    testWidgets('una ruta sin trazado ni paradas no falla', (tester) async {
      await montar(tester, trazado: const [], paradas: const []);
      expect(tester.takeException(), isNull);
      expect(find.textContaining(' · a '), findsNothing);
    });

    testWidgets('crea el ícono del bus como imagen PNG', (tester) async {
      final bytes = await tester.runAsync(crearImagenBus);
      expect(bytes!.sublist(1, 4), 'PNG'.codeUnits);
    });
  });
}
