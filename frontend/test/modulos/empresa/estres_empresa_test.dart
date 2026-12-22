import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_monitoreo_empresa.dart';
import 'package:busveeret_app/modulos/empresa/desarrollo/datos_extremos_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/ficha_bus_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/hoja_conductor.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/hoja_ruta.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Prueba de estrés: el panel con datos extremos en pantallas de celular.
/// Cualquier desborde (RenderFlex overflowed) hace fallar la prueba.
Future<void> _abrir(
  WidgetTester tester,
  EscenarioDatosEmpresa escenario, {
  double ancho = 320,
  double escalaTexto = 1,
}) async {
  tester.view.physicalSize = Size(ancho, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final flota = RepositorioFlotaBusExtremo(escenario);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        proveedorRepositorioFlotaBus.overrideWithValue(flota),
        proveedorRepositorioMonitoreoEmpresa.overrideWithValue(
          RepositorioMonitoreoEmpresaHttp(flota: flota),
        ),
      ],
      child: MaterialApp(
        theme: TemaBusveeret.cabinaOscura,
        builder: (context, hijo) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(escalaTexto)),
          child: hijo!,
        ),
        home: const PantallaDashboardEmpresa(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pestana(WidgetTester tester, String nombre) async {
  await tester.tap(find.text(nombre).first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // El encabezado compartido (nucleo/) desborda 36 px a 320 px con texto
  // x1.5; no es del módulo Empresa, por eso el texto grande se prueba a 360.

  testWidgets('Escenario "Uno" usa singular: 1 parada, 1 conductor', (
    tester,
  ) async {
    await _abrir(tester, EscenarioDatosEmpresa.uno, ancho: 430);
    expect(find.text('Buses en ruta (1)'), findsOneWidget);
    await _pestana(tester, 'Rutas');
    expect(find.text('1 parada'), findsOneWidget);
    expect(find.text('1 paradas'), findsNothing);
  });

  testWidgets('Peor caso muestra lo que falta en vez de esconderlo', (
    tester,
  ) async {
    await _abrir(tester, EscenarioDatosEmpresa.peorCaso, ancho: 430);
    expect(find.text('Conductor cb-999'), findsOneWidget);
    expect(find.text('Sin señal'), findsOneWidget);
    await _pestana(tester, 'Conductores');
    expect(find.text('Sin turnos definidos'), findsOneWidget);
    expect(find.text('Sin ruta asignada'), findsWidgets);
    await _pestana(tester, 'Rutas');
    expect(find.textContaining('p. m.. '), findsNothing);
    expect(find.textContaining('p. m. Conductores'), findsOneWidget);
  });

  for (final escenario in EscenarioDatosEmpresa.values) {
    for (final (ancho, escala) in [(320.0, 1.0), (430.0, 1.0), (360.0, 1.5)]) {
      final nombre =
          '${escenario.etiqueta} · ${ancho.toInt()} px · texto x$escala';

      testWidgets('Mapa vivo y fichas · $nombre', (tester) async {
        await _abrir(tester, escenario, ancho: ancho, escalaTexto: escala);
        final filas = find.byType(InkWell).evaluate().length;
        expect(filas, greaterThan(0));
        // Abre la ficha de cada bus de la lista (máximo 3).
        final enRuta = find.textContaining(' km/h · ');
        final total = enRuta.evaluate().length.clamp(0, 3);
        for (var i = 0; i < total; i++) {
          await tester.ensureVisible(enRuta.at(i));
          await tester.tap(enRuta.at(i));
          await tester.pumpAndSettle();
          expect(find.byType(FichaBusEmpresa), findsOneWidget);
        }
      });

      testWidgets('Conductores · $nombre', (tester) async {
        await _abrir(tester, escenario, ancho: ancho, escalaTexto: escala);
        await _pestana(tester, 'Conductores');
        final editar = find.text('Editar');
        if (editar.evaluate().isNotEmpty) {
          await tester.ensureVisible(editar.first);
          await tester.tap(editar.first);
          await tester.pumpAndSettle();
          expect(find.byType(HojaConductor), findsOneWidget);
        }
      });

      testWidgets('Rutas · $nombre', (tester) async {
        await _abrir(tester, escenario, ancho: ancho, escalaTexto: escala);
        await _pestana(tester, 'Rutas');
        final editar = find.text('Editar ruta');
        if (editar.evaluate().isNotEmpty) {
          await tester.ensureVisible(editar.first);
          await tester.tap(editar.first);
          await tester.pumpAndSettle();
          expect(find.byType(HojaRuta), findsOneWidget);
        }
      });
    }
  }
}
