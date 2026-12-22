import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/hoja_ruta.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/trazado_ruta.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _abrirRutas(WidgetTester tester) async {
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
  await tester.tap(find.text('Rutas'));
  await tester.pumpAndSettle();
}

Future<void> _tocar(WidgetTester tester, Finder objetivo) async {
  await tester.ensureVisible(objetivo);
  await tester.pumpAndSettle();
  await tester.tap(objetivo);
  await tester.pumpAndSettle();
}

/// Toca el lienzo del editor en una posición relativa (0..1).
Future<void> _tocarLienzo(WidgetTester tester, double x, double y) async {
  final lienzo = find.byType(EditorTrazadoRuta);
  await tester.ensureVisible(lienzo);
  await tester.pumpAndSettle();
  final rect = tester.getRect(lienzo);
  await tester.tapAt(rect.topLeft + Offset(rect.width * x, rect.height * y));
  await tester.pumpAndSettle();
}

Finder _camposHoja() => find.descendant(
  of: find.byType(HojaRuta),
  matching: find.byType(TextFormField),
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Trazado de ruta', () {
    test('convertir a pantalla y volver conserva la coordenada', () {
      const marco = MarcoMapaRuta.cali;
      const tamano = Size(320, 320);
      const punto = CoordenadaGeo(latitud: 3.4516, longitud: -76.532);
      final ida = marco.aPantalla(punto, tamano);
      final vuelta = marco.aCoordenada(ida, tamano);
      expect(vuelta.latitud, closeTo(punto.latitud, 0.0001));
      expect(vuelta.longitud, closeTo(punto.longitud, 0.0001));
    });

    test('mide la longitud del recorrido en kilómetros', () {
      const trazado = [
        CoordenadaGeo(latitud: 3.40, longitud: -76.53),
        CoordenadaGeo(latitud: 3.41, longitud: -76.53),
      ];
      expect(MedidasTrazado.longitudKm(trazado), closeTo(1.11, 0.02));
      expect(MedidasTrazado.longitudTexto(trazado), '1,1 km');
    });
  });

  group('Panel Empresa · Rutas', () {
    testWidgets('muestra datos de la ruta y publica un desvío con su motivo', (
      tester,
    ) async {
      await _abrirRutas(tester);

      expect(find.text('Ruta E21 - Norte Sur'), findsOneWidget);
      expect(find.text('3 paradas'), findsOneWidget);
      expect(find.text('1 conductor'), findsNWidgets(2));

      await _tocar(tester, find.text('Cierre vial por evento urbano').first);
      await tester.tap(find.text('Obras en la vía').last);
      await tester.pumpAndSettle();
      await _tocar(tester, find.text('Activar desvío temporal').first);

      expect(find.text('Desvío activo'), findsOneWidget);
      expect(find.textContaining('Motivo: Obras en la vía'), findsOneWidget);

      await _tocar(tester, find.text('Restaurar ruta habitual'));
      expect(find.text('Desvío activo'), findsNothing);
      expect(find.text('Activar desvío temporal'), findsNWidgets(2));
    });

    testWidgets('pide escribir el motivo cuando se elige "Otro motivo"', (
      tester,
    ) async {
      await _abrirRutas(tester);

      await _tocar(tester, find.text('Cierre vial por evento urbano').first);
      await tester.tap(find.text('Otro motivo').last);
      await tester.pumpAndSettle();
      await _tocar(tester, find.text('Activar desvío temporal').first);

      expect(
        find.text('Escribe el motivo para los pasajeros.'),
        findsOneWidget,
      );
      expect(find.text('Desvío activo'), findsNothing);
    });

    testWidgets('crea una ruta trazando el recorrido y marcando paradas', (
      tester,
    ) async {
      await _abrirRutas(tester);
      await _tocar(tester, find.text('Crear ruta de bus'));
      expect(find.text('Nueva ruta de bus'), findsOneWidget);

      await tester.enterText(_camposHoja().at(0), 'Ruta A7 - Oriente');
      await tester.enterText(_camposHoja().at(1), 'Calipso');
      await tester.enterText(_camposHoja().at(2), 'Centro');

      await _tocar(tester, find.text('Crear ruta'));
      expect(
        find.textContaining('Toca el mapa al menos dos veces'),
        findsOneWidget,
      );

      await _tocarLienzo(tester, 0.75, 0.35);
      await _tocarLienzo(tester, 0.55, 0.5);
      await _tocarLienzo(tester, 0.4, 0.55);
      expect(find.textContaining('3 puntos'), findsOneWidget);

      await _tocar(tester, find.text('Marcar paradas'));
      await _tocarLienzo(tester, 0.75, 0.35);
      await _tocarLienzo(tester, 0.4, 0.55);
      expect(find.text('Parada 1'), findsOneWidget);
      expect(find.text('Parada 2'), findsOneWidget);

      await _tocar(tester, find.text('Crear ruta'));

      expect(find.byType(HojaRuta), findsNothing);
      expect(find.text('Ruta creada: Ruta A7 - Oriente.'), findsOneWidget);
      expect(find.text('Ruta A7 - Oriente'), findsOneWidget);
      expect(find.text('Calipso → Centro'), findsOneWidget);
    });

    testWidgets('edita una ruta y la deja con abordaje libre', (tester) async {
      await _abrirRutas(tester);

      await _tocar(tester, find.text('Editar ruta').first);
      expect(find.text('Editar ruta'), findsWidgets);

      await tester.enterText(_camposHoja().at(0), 'Ruta E21 Express');
      await _tocar(tester, find.text('Paradas oficiales').last);
      await _tocar(tester, find.text('Guardar ruta'));

      expect(find.byType(HojaRuta), findsNothing);
      expect(find.text('Ruta E21 Express'), findsOneWidget);
      expect(find.text('Abordaje libre'), findsNWidgets(2));
    });
  });
}
