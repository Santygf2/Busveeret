import 'dart:async';

import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_monitoreo_empresa.dart';
import 'package:busveeret_app/modulos/empresa/dominio/eventos_flota.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_registro_empresa.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _MonitoreoContado implements RepositorioMonitoreoEmpresa {
  _MonitoreoContado(this.flota);

  final RepositorioFlotaBus flota;
  int consultas = 0;
  int canalesAbiertos = 0;

  @override
  Future<TableroFlota> obtenerTablero() {
    consultas++;
    return flota.obtenerTableroFlota();
  }

  @override
  Stream<EventoFlota> escucharEventos() {
    late final StreamController<EventoFlota> canal;
    canal = StreamController(
      onListen: () => canalesAbiertos++,
      onCancel: () => canalesAbiertos--,
    );
    return canal.stream;
  }
}

Future<_MonitoreoContado> _abrir(WidgetTester tester, Widget pantalla) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final flota = RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero);
  final monitoreo = _MonitoreoContado(flota);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        proveedorRepositorioFlotaBus.overrideWithValue(flota),
        proveedorRepositorioMonitoreoEmpresa.overrideWithValue(monitoreo),
      ],
      child: MaterialApp(theme: TemaBusveeret.cabinaOscura, home: pantalla),
    ),
  );
  await tester.pumpAndSettle();
  return monitoreo;
}

Future<void> _atras(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('atrás en el registro retrocede un paso sin perder datos', (
    tester,
  ) async {
    await _abrir(tester, const PantallaRegistroEmpresa());
    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'Expreso Palmira');
    await tester.enterText(campos.at(1), '901555666-2');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Teléfono de contacto'), findsOneWidget);

    await _atras(tester);
    expect(find.text('Expreso Palmira'), findsOneWidget);
    expect(find.text('901555666-2'), findsOneWidget);
  });

  testWidgets('el error de un campo se quita en cuanto se corrige', (
    tester,
  ) async {
    await _abrir(tester, const PantallaRegistroEmpresa());
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa la razón social.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Expreso Palmira');
    await tester.pumpAndSettle();
    expect(find.text('Ingresa la razón social.'), findsNothing);
  });

  testWidgets('"siguiente" en la contraseña pasa a confirmarla', (
    tester,
  ) async {
    await _abrir(tester, const PantallaRegistroEmpresa());
    var campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'Expreso Palmira');
    await tester.enterText(campos.at(1), '901555666-2');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'operaciones@expreso.co');
    await tester.enterText(campos.at(1), '6025550101');
    await tester.enterText(campos.at(2), 'Carrera 1 # 70-115, Cali');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    campos = find.byType(TextFormField);
    expect(campos, findsNWidgets(2));
    await tester.showKeyboard(campos.at(0));
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    final confirmar = tester.widget<EditableText>(
      find.descendant(of: campos.at(1), matching: find.byType(EditableText)),
    );
    expect(confirmar.focusNode.hasFocus, isTrue);
  });

  testWidgets('atrás en Conductores vuelve al mapa y allí sale de la app', (
    tester,
  ) async {
    final salidas = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (llamada) async {
        if (llamada.method == 'SystemNavigator.pop') salidas.add(llamada);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _abrir(tester, const PantallaDashboardEmpresa());
    await tester.tap(find.text('Conductores'));
    await tester.pumpAndSettle();
    expect(find.text('Registrar conductor'), findsOneWidget);

    await _atras(tester);
    expect(find.text('Registrar conductor'), findsNothing);
    expect(salidas, isEmpty);

    await _atras(tester);
    expect(salidas, hasLength(1));
  });

  testWidgets('en segundo plano suelta el canal y al volver se reconecta', (
    tester,
  ) async {
    final monitoreo = await _abrir(tester, const PantallaDashboardEmpresa());
    expect(monitoreo.canalesAbiertos, 1);

    for (final estado in [
      AppLifecycleState.resumed,
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(estado);
    }
    await tester.pump();
    final alSalir = monitoreo.consultas;
    await tester.pump(const Duration(minutes: 2));
    expect(monitoreo.canalesAbiertos, 0);
    expect(monitoreo.consultas, alSalir);

    for (final estado in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(estado);
    }
    await tester.pumpAndSettle();
    expect(monitoreo.canalesAbiertos, 1);
    expect(monitoreo.consultas, greaterThan(alSalir));
  });
}
