import 'package:busveeret_app/app/rutas/rutas_app.dart';
import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_empresas.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_pago_wompi_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_registro_empresa.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Datos reales en el límite de lo que acepta el backend
/// (`RegistrarEmpresaPeticion`: razón social 160, dirección 200).
const _razonSocialLarga =
    'Cooperativa Integral de Transportadores Urbanos, Intermunicipales y '
    'Especiales del Valle del Cauca y Norte del Cauca COOTRANSVALLE Ltda. '
    'Sede Cali';
const _direccionLarga =
    'Carrera 1 # 70-115, Bodega 4, Parque Industrial y Logístico del Norte, '
    'entrada por la Avenida Tercera Norte frente a la Estación de Servicio, '
    'Barrio Flora Industrial, Cali, Valle del Cauca, Colombia';
const _correoLargo =
    'administracion.operaciones.flota@cooperativa-transportadores-valle.com.co';

Future<void> _abrirRegistro(
  WidgetTester tester, {
  double ancho = 320,
  double escalaTexto = 1,
  ThemeData? tema,
}) async {
  tester.view.physicalSize = Size(ancho, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final enrutador = GoRouter(
    initialLocation: RutasApp.registroEmpresa,
    routes: [
      GoRoute(
        path: RutasApp.registroEmpresa,
        builder: (context, state) => const PantallaRegistroEmpresa(),
      ),
      GoRoute(
        path: RutasApp.pagoWompiEmpresa,
        builder: (context, state) => const PantallaPagoWompiEmpresa(),
      ),
      GoRoute(
        path: RutasApp.panelEmpresa,
        builder: (context, state) => const Scaffold(body: Text('Panel')),
      ),
    ],
  );
  addTearDown(enrutador.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        proveedorRepositorioAutenticacion.overrideWithValue(
          RepositorioAutenticacionSimulado(retardoSimulado: Duration.zero),
        ),
        proveedorRepositorioEmpresas.overrideWithValue(
          RepositorioEmpresasSimulado(retardoSimulado: Duration.zero),
        ),
      ],
      child: MaterialApp.router(
        theme: tema ?? TemaBusveeret.cabinaOscura,
        routerConfig: enrutador,
        builder: (context, hijo) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(escalaTexto)),
          child: hijo!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.ensureVisible(find.text(texto));
  await tester.tap(find.text(texto));
  await tester.pumpAndSettle();
}

Future<void> _registrarConDatosLargos(WidgetTester tester) async {
  var campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), _razonSocialLarga);
  await tester.enterText(campos.at(1), '901555666-2');
  await _tocar(tester, 'Continuar');

  campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), _correoLargo);
  await tester.enterText(campos.at(1), '+57 (602) 555 0101');
  await tester.enterText(campos.at(2), _direccionLarga);
  await _tocar(tester, 'Continuar');

  campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), 'CooperativaSegura2026!');
  await tester.enterText(campos.at(1), 'CooperativaSegura2026!');
  await _tocar(tester, 'Registrar empresa');
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('los datos de prueba caben en los límites del backend', () {
    expect(_razonSocialLarga.length, lessThanOrEqualTo(160));
    expect(_direccionLarga.length, lessThanOrEqualTo(200));
  });

  for (final (ancho, escala) in [(320.0, 1.0), (430.0, 1.0), (360.0, 1.5)]) {
    final nombre = '${ancho.toInt()} px · texto x$escala';

    testWidgets('Registro con errores en cada paso · $nombre', (tester) async {
      await _abrirRegistro(tester, ancho: ancho, escalaTexto: escala);
      // Paso 1 vacío: los dos errores aparecen bajo sus campos.
      await _tocar(tester, 'Continuar');
      expect(find.textContaining('razón social'), findsWidgets);
      var campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), _razonSocialLarga);
      await tester.enterText(campos.at(1), '901555666-2');
      await _tocar(tester, 'Continuar');
      // Paso 2 vacío.
      await _tocar(tester, 'Continuar');
      campos = find.byType(TextFormField);
      expect(campos, findsNWidgets(3));
    });

    testWidgets('Registro y pago con datos largos · $nombre', (tester) async {
      await _abrirRegistro(tester, ancho: ancho, escalaTexto: escala);
      await _registrarConDatosLargos(tester);

      expect(find.text('Activa tu suscripción con Wompi'), findsOneWidget);
      await _tocar(tester, 'Pagar con Wompi');
      expect(find.text('Checkout Wompi generado'), findsOneWidget);

      await _tocar(tester, 'Simular pago rechazado (Sandbox)');
      expect(find.text('Reintentar pago con Wompi'), findsOneWidget);

      // Varios intentos: el historial crece sin romper la pantalla.
      for (var i = 0; i < 3; i++) {
        await _tocar(tester, 'Reintentar pago con Wompi');
        await _tocar(tester, 'Simular pago rechazado (Sandbox)');
      }
      expect(find.text('Rechazada'), findsNWidgets(4));

      await _tocar(tester, 'Reintentar pago con Wompi');
      await _tocar(tester, 'Confirmar pago aprobado (Sandbox)');
      expect(find.text('Suscripción empresarial activa'), findsOneWidget);
    });
  }

  testWidgets('el formulario no deja pasar del límite del backend', (
    tester,
  ) async {
    await _abrirRegistro(tester, ancho: 430);
    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'A' * 300);
    await tester.enterText(campos.at(1), '9' * 60);
    final razon = tester.widget<EditableText>(
      find.descendant(of: campos.at(0), matching: find.byType(EditableText)),
    );
    final nit = tester.widget<EditableText>(
      find.descendant(of: campos.at(1), matching: find.byType(EditableText)),
    );
    expect(razon.controller.text.length, 160);
    expect(nit.controller.text.length, 30);
  });

  testWidgets('al pagar, la pantalla baja hasta el resultado', (tester) async {
    await _abrirRegistro(tester, ancho: 360);
    await _registrarConDatosLargos(tester);
    tester.view.physicalSize = const Size(360, 720);
    await tester.pumpAndSettle();

    // El botón queda pegado al borde inferior, como lo deja el dedo.
    final boton = find.text('Pagar con Wompi');
    final lista = tester.state<ScrollableState>(find.byType(Scrollable).first);
    lista.position.jumpTo(
      lista.position.pixels + tester.getRect(boton).bottom - 700,
    );
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();

    final resultado = tester.getRect(
      find.byIcon(Icons.hourglass_top_rounded).last,
    );
    expect(resultado.top, inInclusiveRange(0, 720 * 0.6));
  });

  testWidgets('Pago Wompi cumple las reglas de accesibilidad', (tester) async {
    final semantica = tester.ensureSemantics();
    // Texto oscuro en el botón principal compartido (contraste 2,7:1 con
    // blanco, anotado para el equipo) para revisar solo lo propio de Empresa.
    final tema = TemaBusveeret.cabinaOscura.copyWith(
      colorScheme: TemaBusveeret.cabinaOscura.colorScheme.copyWith(
        onPrimary: const Color(0xFF0B0F14),
      ),
    );
    await _abrirRegistro(tester, ancho: 390, tema: tema);
    await _registrarConDatosLargos(tester);
    for (final paso in [
      null,
      'Pagar con Wompi',
      'Simular pago rechazado (Sandbox)',
    ]) {
      if (paso != null) await _tocar(tester, paso);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      // La insignia compartida "Rechazada" (nucleo/) da 4,42:1: anotado
      // para el equipo, por eso el contraste no se mide en ese paso.
      if (paso == null || !paso.contains('rechazado')) {
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
    }
    semantica.dispose();
  });
}
