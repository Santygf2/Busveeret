import 'package:busveeret_app/app/aplicacion_busveeret.dart';
import 'package:busveeret_app/app/rutas/enrutador_app.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'renderiza la bienvenida con Usuario y Empresa, centra las 3 opciones y abre el registro minimalista de Pasajero',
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
    // En pruebas no hay plugin nativo de video: tras agotar el tiempo de espera
    // de respaldo, la bienvenida revela dinámicamente el título y los botones.
    await tester.pump(const Duration(milliseconds: 8100));
    await tester.pump(const Duration(milliseconds: 1400));

    expect(find.text('Ubica. Sigue. Viaja.'), findsOneWidget);
    expect(find.text('Usuario'), findsOneWidget);
    expect(find.text('Empresa'), findsOneWidget);
    expect(find.text('Conductor'), findsNothing);

    await tester.ensureVisible(find.text('Usuario'));
    await tester.tap(find.text('Usuario'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Pasajero'), findsOneWidget);
    expect(find.text('Conductor bus'), findsOneWidget);
    expect(find.text('Conductor particular'), findsOneWidget);
    expect(find.text('Volver'), findsOneWidget);

    await tester.ensureVisible(find.text('Pasajero'));
    await tester.tap(find.text('Pasajero'));
    // Avanza los 48 fotogramas de transición continua (`pasajeros_registro.mp4`)
    await tester.pump(const Duration(milliseconds: 2900));
    await tester.pumpAndSettle();

    expect(find.text('Crea tu cuenta'), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);

    final camposDatos = find.byType(TextFormField);
    await tester.enterText(camposDatos.at(0), 'Sofía Ramírez');
    await tester.enterText(camposDatos.at(1), 'sofia.nueva@busveeret.co');
    await tester.enterText(camposDatos.at(2), 'ClaveSegura2026!');

    await tester.ensureVisible(find.text('Continuar'));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(find.text('Verifica tu correo'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '123456');
    await tester.ensureVisible(find.text('Crear cuenta'));
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();

    expect(find.text('Panel de pasajero'), findsOneWidget);
    expect(find.text('Sofía Ramírez'), findsOneWidget);
  });

  testWidgets('renderiza la pantalla de acceso sin plantillas repetidas',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          proveedorMostrarSplash.overrideWithValue(false),
        ],
        child: const AplicacionBusveeret(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BusVeeret'), findsOneWidget);
    expect(find.text('Ingresa a tu ruta'), findsOneWidget);
    expect(find.text('Pasajero'), findsOneWidget);
    expect(find.text('Empresa'), findsOneWidget);
    expect(find.text('Ingresar a cabina'), findsOneWidget);
  });

  testWidgets(
      'transiciona continuamente hacia la cabina de Conductor bus y valida acceso',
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

    await tester.ensureVisible(find.text('Usuario'));
    await tester.tap(find.text('Usuario'));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.ensureVisible(find.text('Conductor bus'));
    await tester.tap(find.text('Conductor bus'));
    await tester.pump(const Duration(milliseconds: 2900));
    await tester.pumpAndSettle();

    expect(find.text('Acceso a cabina'), findsOneWidget);
    expect(find.text('Ingresar a cabina'), findsOneWidget);

    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), '1020304050');
    await tester.enterText(campos.at(1), 'BUS-A1B2C3');

    await tester.ensureVisible(find.text('Ingresar a cabina'));
    await tester.tap(find.text('Ingresar a cabina'));
    await tester.pumpAndSettle();

    expect(find.text('Cabina de turno'), findsOneWidget);
  });

  testWidgets(
      'transiciona continuamente hacia el registro de Conductor particular y guía a certificados',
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

    await tester.ensureVisible(find.text('Usuario'));
    await tester.tap(find.text('Usuario'));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.ensureVisible(find.text('Conductor particular'));
    await tester.tap(find.text('Conductor particular'));
    await tester.pump(const Duration(milliseconds: 2900));
    await tester.pumpAndSettle();

    expect(find.text('Regístrate como conductor'), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);

    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'Andrés Morales');
    await tester.enterText(campos.at(1), 'andres.conductor@busveeret.co');
    await tester.enterText(campos.at(2), 'ClaveSegura2026!');

    await tester.ensureVisible(find.text('Continuar'));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(find.text('Verifica tu correo'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '123456');
    await tester.ensureVisible(find.text('Crear cuenta y subir certificados'));
    await tester.tap(find.text('Crear cuenta y subir certificados'));
    await tester.pumpAndSettle();

    expect(find.text('Sube tus documentos de verificación'), findsOneWidget);
  });

  testWidgets(
      'transiciona continuamente hacia Empresa y alterna a Iniciar sesión en la misma plantilla',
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

    expect(find.text('Panel de flota empresarial'), findsOneWidget);
  });
}
