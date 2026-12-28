import 'dart:math';

import 'package:busveeret_app/app/tema/colores_busveeret.dart';
import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/nucleo/widgets/barra_segmentada_busveeret.dart';
import 'package:busveeret_app/nucleo/widgets/boton_accion_busveeret.dart';
import 'package:busveeret_app/nucleo/widgets/encabezado_marca_busveeret.dart';
import 'package:busveeret_app/nucleo/widgets/insignia_estado.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

double _contraste(Color texto, Color fondo) {
  final a = Color.alphaBlend(texto, fondo).computeLuminance();
  final b = fondo.computeLuminance();
  return (max(a, b) + 0.05) / (min(a, b) + 0.05);
}

Future<void> _mostrar(
  WidgetTester tester,
  Widget hijo, {
  double ancho = 320,
  double escala = 1.5,
}) async {
  tester.view.physicalSize = Size(ancho, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: TemaBusveeret.cabinaOscura,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(escala)),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [hijo]),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('los colores del tema cumplen WCAG AA', (tester) async {
    for (final tema in [TemaBusveeret.cabinaOscura, TemaBusveeret.claro]) {
      final c = tema.colorScheme;
      expect(_contraste(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5));
      expect(_contraste(c.onError, c.error), greaterThanOrEqualTo(4.5));
      expect(_contraste(c.primary, c.surface), greaterThanOrEqualTo(4.5));
      expect(_contraste(c.error, c.surface), greaterThanOrEqualTo(4.5));

      final entradas = tema.inputDecorationTheme;
      expect(
        _contraste(entradas.hintStyle!.color!, entradas.fillColor!),
        greaterThanOrEqualTo(4.5),
      );
      final t = tema.textTheme;
      for (final estilo in [
        t.displayLarge, t.displayMedium, t.displaySmall, //
        t.headlineLarge, t.headlineMedium, t.headlineSmall,
        t.titleLarge, t.titleMedium, t.titleSmall,
        t.bodyLarge, t.bodyMedium, t.bodySmall,
        t.labelLarge, t.labelMedium, t.labelSmall,
      ]) {
        expect(
          _contraste(estilo!.color!, tema.scaffoldBackgroundColor),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });

  testWidgets('la insignia de alerta se lee sobre las superficies oscuras', (
    tester,
  ) async {
    const rojo = ColoresBusveeret.alertaRojaCabina;
    for (final superficie in [
      ColoresBusveeret.asfalto,
      ColoresBusveeret.superficieCabina,
    ]) {
      final fondo = Color.alphaBlend(rojo.withValues(alpha: 0.2), superficie);
      expect(_contraste(rojo, fondo), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('el encabezado cabe en 320 px con letra al 150 %', (
    tester,
  ) async {
    await _mostrar(
      tester,
      const EncabezadoMarcaBusveeret(
        accionDerecha: InsigniaEstado(
          texto: 'Conductor particular',
          tono: TonoInsigniaEstado.activo,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await _mostrar(tester, const EncabezadoMarcaBusveeret());
    expect(tester.takeException(), isNull);
  });

  testWidgets('la barra segmentada mide 48 px y anuncia la selección', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    var elegido = 'a';
    await _mostrar(
      tester,
      BarraSegmentadaBusveeret<String>(
        opciones: const [
          OpcionSegmentada(valor: 'a', etiqueta: 'Pasajero'),
          OpcionSegmentada(valor: 'b', etiqueta: 'Empresa'),
        ],
        valorSeleccionado: elegido,
        alSeleccionar: (valor) => elegido = valor,
      ),
      escala: 1,
    );
    expect(
      tester.getSize(find.byType(AnimatedContainer).first).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSemantics(find.text('Pasajero')),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(
      tester.getSemantics(find.text('Empresa')),
      isSemantics(isSelected: false, isButton: true),
    );
    await tester.tap(find.text('Empresa'));
    expect(elegido, 'b');
    semantica.dispose();
  });

  testWidgets('un botón desactivado sigue siendo legible', (tester) async {
    await _mostrar(
      tester,
      const BotonAccionBusveeret(etiqueta: 'Continuar', alPresionar: null),
    );
    final tema = TemaBusveeret.cabinaOscura;
    final fondo = Color.alphaBlend(
      tema.colorScheme.primary.withValues(alpha: 0.40),
      tema.scaffoldBackgroundColor,
    );
    final texto = tester.widget<Text>(find.text('Continuar')).style!.color!;
    expect(_contraste(texto, fondo), greaterThanOrEqualTo(4.5));
  });
}
