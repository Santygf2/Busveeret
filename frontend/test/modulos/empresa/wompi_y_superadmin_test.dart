import 'package:busveeret_app/app/aplicacion_busveeret.dart';
import 'package:busveeret_app/app/rutas/enrutador_app.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_empresas.dart';
import 'package:busveeret_app/modulos/superadmin/datos/repositorio_superadmin.dart';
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
      proveedorRepositorioEmpresas.overrideWithValue(
        RepositorioEmpresasSimulado(retardoSimulado: Duration.zero),
      ),
      proveedorRepositorioSuperAdmin.overrideWithValue(
        RepositorioSuperAdminSimulado(retardoSimulado: Duration.zero),
      ),
    ],
    child: const AplicacionBusveeret(),
  );
}

/// Recorre los 3 pasos del registro de empresa (Empresa, Contacto, Acceso).
Future<void> _completarRegistroEmpresa(
  WidgetTester tester, {
  required String nit,
}) async {
  Future<void> continuar(String etiqueta) async {
    await tester.ensureVisible(find.text(etiqueta));
    await tester.tap(find.text(etiqueta));
    await tester.pumpAndSettle();
  }

  var campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), 'Rutas Andinas S.A.S.');
  await tester.enterText(campos.at(1), nit);
  await continuar('Continuar');

  campos = find.byType(TextFormField);
  await tester.enterText(
    campos.at(0),
    'contacto${nit.replaceAll('-', '')}@rutasandinas.co',
  );
  await tester.enterText(campos.at(1), '+573009998877');
  await tester.enterText(campos.at(2), 'Av. Boyacá # 80-15, Bogotá');
  await continuar('Continuar');

  campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), 'AndinaSegura2026!');
  await tester.enterText(campos.at(1), 'AndinaSegura2026!');
  await continuar('Registrar empresa');
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Pago Wompi Empresa y Panel SuperAdmin (Tarea 4.4)', () {
    testWidgets(
      'registra empresa, genera checkout Wompi COP y activa suscripción',
      (tester) async {
        await tester.pumpWidget(_construirAppPruebas());
        await tester.pumpAndSettle();

        await tester.tap(find.text('Empresa'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Registrar empresa'));
        await tester.tap(find.text('Registrar empresa'));
        await tester.pumpAndSettle();

        await _completarRegistroEmpresa(tester, nit: '901555666-2');

        expect(find.text('Activa tu suscripción con Wompi'), findsOneWidget);
        expect(find.text('Rutas Andinas S.A.S.'), findsOneWidget);

        await tester.ensureVisible(find.text('Pagar con Wompi'));
        await tester.tap(find.text('Pagar con Wompi'));
        await tester.pumpAndSettle();

        expect(find.text('Checkout Wompi generado'), findsOneWidget);

        await tester.ensureVisible(
          find.text('Confirmar pago aprobado (Sandbox)'),
        );
        await tester.tap(find.text('Confirmar pago aprobado (Sandbox)'));
        await tester.pumpAndSettle();

        expect(find.text('Suscripción empresarial activa'), findsOneWidget);
        expect(find.text('Ir al panel empresarial'), findsOneWidget);
      },
    );

    testWidgets('muestra el pago rechazado por Wompi y permite reintentarlo', (
      tester,
    ) async {
      await tester.pumpWidget(_construirAppPruebas());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Empresa'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Registrar empresa'));
      await tester.tap(find.text('Registrar empresa'));
      await tester.pumpAndSettle();

      await _completarRegistroEmpresa(tester, nit: '901777888-1');

      await tester.ensureVisible(find.text('Pagar con Wompi'));
      await tester.tap(find.text('Pagar con Wompi'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Simular pago rechazado (Sandbox)'));
      await tester.tap(find.text('Simular pago rechazado (Sandbox)'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Wompi rechazó el pago'), findsOneWidget);
      expect(find.text('Rechazada'), findsOneWidget);
      expect(find.text('Reintentar pago con Wompi'), findsOneWidget);
    });

    testWidgets(
      'muestra el NIT duplicado debajo de su campo en el primer paso',
      (tester) async {
        await tester.pumpWidget(_construirAppPruebas());
        await tester.pumpAndSettle();

        await tester.tap(find.text('Empresa'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Registrar empresa'));
        await tester.tap(find.text('Registrar empresa'));
        await tester.pumpAndSettle();

        // 900123456-7 ya existe en el repositorio simulado.
        await _completarRegistroEmpresa(tester, nit: '900123456-7');

        expect(
          find.text('Ese NIT ya está registrado en Busveeret.'),
          findsOneWidget,
        );
        expect(find.text('Continuar'), findsOneWidget);
      },
    );

    testWidgets(
      'permite a SuperAdmin aprobar conductor particular y suspender/reactivar empresa',
      (tester) async {
        await tester.pumpWidget(_construirAppPruebas());
        await tester.pumpAndSettle();

        final campos = find.byType(TextFormField);
        await tester.enterText(campos.at(0), 'superadmin@busveeret.co');
        await tester.enterText(campos.at(1), 'SuperAdmin2026!');

        await tester.ensureVisible(find.text('Entrar como pasajero'));
        await tester.tap(find.text('Entrar como pasajero'));
        await tester.pumpAndSettle();

        expect(find.text('Aprobaciones y control de flota'), findsOneWidget);
        expect(find.text('Solicitud sol-101'), findsOneWidget);

        // Aprobar conductor particular pendiente
        await tester.ensureVisible(find.text('Aprobar'));
        await tester.tap(find.text('Aprobar'));
        await tester.pumpAndSettle();

        expect(find.text('Aprobada'), findsOneWidget);

        // Cambiar a pestaña Empresas y suspender con motivo obligatorio
        await tester.ensureVisible(find.text('Empresas'));
        await tester.tap(find.text('Empresas'));
        await tester.pumpAndSettle();

        expect(find.text('Transportes del Valle S.A.S.'), findsOneWidget);

        final botonSuspender = find.text('Suspender empresa').first;
        await tester.ensureVisible(botonSuspender);
        await tester.tap(botonSuspender);
        await tester.pumpAndSettle();

        // Ingresar justificación obligatoria en el diálogo
        final campoMotivo = find.byType(TextFormField).last;
        await tester.enterText(
          campoMotivo,
          'Documentación operativa vencida tras auditoría.',
        );
        await tester.tap(
          find.widgetWithText(FilledButton, 'Suspender empresa'),
        );
        await tester.pumpAndSettle();

        expect(find.text('Empresa suspendida'), findsOneWidget);

        // Reactivar empresa suspendida
        await tester.ensureVisible(find.text('Reactivar empresa'));
        await tester.tap(find.text('Reactivar empresa'));
        await tester.pumpAndSettle();

        expect(find.text('Suscripción activa'), findsOneWidget);
      },
    );
  });
}
