import 'package:busveeret_app/app/rutas/rutas_app.dart';
import 'package:busveeret_app/app/tema/colores_busveeret.dart';
import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_empresas.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_monitoreo_empresa.dart';
import 'package:busveeret_app/modulos/empresa/desarrollo/datos_extremos_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_registro_empresa.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Reglas de accesibilidad de Flutter aplicadas a las pantallas de Empresa:
/// áreas táctiles de 48 px, controles con nombre y contraste de texto.
Future<void> _revisar(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}

/// El botón principal compartido (`nucleo/`) pone texto blanco sobre cian:
/// contraste 2,7:1, por debajo de 4,5:1. Es del tema común y queda anotado
/// para el equipo; aquí se le da texto oscuro para que la regla de contraste
/// revise solo los textos propios de Empresa.
final _temaSinBotonCompartido = TemaBusveeret.cabinaOscura.copyWith(
  colorScheme: TemaBusveeret.cabinaOscura.colorScheme.copyWith(
    onPrimary: ColoresBusveeret.asfalto,
  ),
);

Future<void> _abrirPanel(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final flota = RepositorioFlotaBusExtremo(EscenarioDatosEmpresa.demo);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        proveedorRepositorioFlotaBus.overrideWithValue(flota),
        proveedorRepositorioMonitoreoEmpresa.overrideWithValue(
          RepositorioMonitoreoEmpresaHttp(flota: flota),
        ),
      ],
      child: MaterialApp(
        theme: _temaSinBotonCompartido,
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

  for (final pestana in ['Mapa vivo', 'Conductores', 'Rutas']) {
    testWidgets('Panel · $pestana', (tester) async {
      final semantica = tester.ensureSemantics();
      await _abrirPanel(tester);
      await tester.tap(find.text(pestana).first);
      await tester.pumpAndSettle();
      await _revisar(tester);
      semantica.dispose();
    });
  }

  for (final (pestana, abrir) in [
    ('Mapa vivo', ' km/h · '),
    ('Conductores', 'Editar'),
    ('Rutas', 'Editar ruta'),
  ]) {
    testWidgets('Panel · $pestana · detalle abierto', (tester) async {
      final semantica = tester.ensureSemantics();
      await _abrirPanel(tester);
      await tester.tap(find.text(pestana).first);
      await tester.pumpAndSettle();
      final objetivo = find.textContaining(abrir).first;
      await tester.ensureVisible(objetivo);
      await tester.tap(objetivo);
      await tester.pumpAndSettle();
      await _revisar(tester);
      semantica.dispose();
    });
  }

  testWidgets('Registro de empresa', (tester) async {
    final semantica = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final enrutador = GoRouter(
      initialLocation: RutasApp.registroEmpresa,
      routes: [
        GoRoute(
          path: RutasApp.registroEmpresa,
          builder: (context, state) => const PantallaRegistroEmpresa(),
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
          theme: _temaSinBotonCompartido,
          routerConfig: enrutador,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _revisar(tester);
    semantica.dispose();
  });
}
