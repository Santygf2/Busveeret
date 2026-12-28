import 'package:busveeret_app/app/aplicacion_busveeret.dart';
import 'package:busveeret_app/app/rutas/enrutador_app.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_registro_empresa.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Widget _construirAppPruebas() {
  return ProviderScope(
    overrides: [
      proveedorMostrarSplash.overrideWithValue(false),
      proveedorRepositorioAutenticacion.overrideWithValue(
        RepositorioAutenticacionSimulado(retardoSimulado: Duration.zero),
      ),
    ],
    child: const AplicacionBusveeret(),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('PantallaAcceso multi-rol (Tarea 4.2)', () {
    testWidgets('autentica Pasajero con correo y contraseña', (tester) async {
      await tester.pumpWidget(_construirAppPruebas());
      await tester.pumpAndSettle();

      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), 'camila@busveeret.co');
      await tester.enterText(campos.at(1), 'ClaveSegura2026!');

      await tester.ensureVisible(find.text('Entrar como pasajero'));
      await tester.tap(find.text('Entrar como pasajero'));
      await tester.pumpAndSettle();

      expect(find.text('Panel de pasajero'), findsOneWidget);
      expect(find.text('Camila Pérez'), findsOneWidget);
    });

    testWidgets('autentica Empresa con correo corporativo, contraseña y OTP',
        (tester) async {
      await tester.pumpWidget(_construirAppPruebas());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Empresa'));
      await tester.pumpAndSettle();

      expect(find.text('Acceso para empresas de bus'), findsOneWidget);

      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), 'admin@transvalle.co');
      await tester.enterText(campos.at(1), 'EmpresaSegura2026!');
      await tester.enterText(campos.at(2), '123456');

      await tester.ensureVisible(find.text('Entrar al panel empresarial'));
      await tester.tap(find.text('Entrar al panel empresarial'));
      await tester.pumpAndSettle();

      expect(find.byType(PantallaDashboardEmpresa), findsOneWidget);
    });

    testWidgets(
        'autentica Conductor de Bus desde su pantalla dedicada y bloquea empresa inactiva',
        (tester) async {
      await tester.pumpWidget(_construirAppPruebas());
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Ingresar a cabina'));
      await tester.tap(find.text('Ingresar a cabina'));
      await tester.pumpAndSettle();

      expect(find.text('Acceso a cabina'), findsOneWidget);

      // Caso 1: Empresa pendiente de pago -> bloqueado
      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), '1098765432');
      await tester.enterText(campos.at(1), 'BUS-PAGO01');
      await tester.ensureVisible(find.text('Ingresar a cabina'));
      await tester.tap(find.text('Ingresar a cabina'));
      await tester.pumpAndSettle();

      expect(find.textContaining('suscripción de tu empresa no está activa'),
          findsOneWidget);

      // Caso 2: Empresa activa -> ingresa al turno
      await tester.enterText(campos.at(0), '1020304050');
      await tester.enterText(campos.at(1), 'BUS-A1B2C3');
      await tester.tap(find.text('Ingresar a cabina'));
      await tester.pumpAndSettle();

      expect(find.text('Cabina de turno'), findsOneWidget);
      expect(find.textContaining('Jairo Ramírez'), findsOneWidget);
      expect(find.textContaining('BUS-A1B2C3'), findsOneWidget);
    });

    testWidgets('permite abrir el formulario de registro de empresa',
        (tester) async {
      await tester.pumpWidget(_construirAppPruebas());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Empresa'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Registrar empresa'));
      await tester.tap(find.text('Registrar empresa'));
      await tester.pumpAndSettle();

      expect(find.byType(PantallaRegistroEmpresa), findsOneWidget);
    });
  });
}
