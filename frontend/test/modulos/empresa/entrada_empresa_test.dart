import 'package:busveeret_app/app/aplicacion_busveeret.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'desde la bienvenida se llega a Empresa, se alterna a Iniciar sesión en la misma plantilla',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          proveedorRepositorioAutenticacion.overrideWithValue(
            RepositorioAutenticacionSimulado(retardoSimulado: Duration.zero),
          ),
        ],
        child: const AplicacionBusveeret(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 8100));
    await tester.pump(const Duration(milliseconds: 1400));

    await tester.ensureVisible(find.text('Empresa'));
    await tester.tap(find.text('Empresa'));
    await tester.pump(const Duration(milliseconds: 2900));
    await tester.pumpAndSettle();

    expect(find.text('Registra tu empresa de bus'), findsOneWidget);

    await tester.ensureVisible(find.text('Inicia sesión'));
    await tester.tap(find.text('Inicia sesión'));
    await tester.pumpAndSettle();

    expect(find.text('Acceso para empresas de bus'), findsOneWidget);
    expect(find.text('Entrar al panel empresarial'), findsOneWidget);

    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'admin@transvalle.co');
    await tester.enterText(campos.at(1), 'EmpresaSegura2026!');
    await tester.enterText(campos.at(2), '123456');

    await tester.ensureVisible(find.text('Entrar al panel empresarial'));
    await tester.tap(find.text('Entrar al panel empresarial'));
    await tester.pumpAndSettle();

    expect(find.byType(PantallaDashboardEmpresa), findsOneWidget);
  });
}
