import 'package:busveeret_app/app/aplicacion_busveeret.dart';
import 'package:busveeret_app/app/rutas/enrutador_app.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/conductor_particular/datos/selector_archivo_certificado.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/autenticacion/modelos/modelos_autenticacion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _SelectorArchivoPrueba implements SelectorArchivoCertificado {
  @override
  Future<ArchivoCertificadoLocal?> seleccionarArchivo(
    TipoCertificadoParticular tipo,
  ) async {
    return ArchivoCertificadoLocal(
      tipo: tipo,
      nombreArchivo: '${tipo.claveApi}_vigente.jpg',
      bytes: const [1, 2, 3, 4],
    );
  }
}

Widget _construirAppPruebas() {
  return ProviderScope(
    overrides: [
      proveedorMostrarSplash.overrideWithValue(false),
      proveedorRepositorioAutenticacion.overrideWithValue(
        RepositorioAutenticacionSimulado(retardoSimulado: Duration.zero),
      ),
      proveedorSelectorArchivoCertificado.overrideWithValue(
        _SelectorArchivoPrueba(),
      ),
    ],
    child: const AplicacionBusveeret(),
  );
}

Future<void> _iniciarSesionComo(
  WidgetTester tester, {
  required String correo,
  required String contrasena,
}) async {
  await tester.pumpWidget(_construirAppPruebas());
  await tester.pumpAndSettle();

  final campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), correo);
  await tester.enterText(campos.at(1), contrasena);
  await tester.ensureVisible(find.text('Entrar como pasajero'));
  await tester.tap(find.text('Entrar como pasajero'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Selector de perfil y certificados (Tarea 4.3)', () {
    testWidgets(
      'permite alternar Pasajero <-> Conductor Particular sin cerrar sesión si está aprobado',
      (tester) async {
        await _iniciarSesionComo(
          tester,
          correo: 'camila@busveeret.co',
          contrasena: 'ClaveSegura2026!',
        );

        expect(find.text('Panel de pasajero'), findsOneWidget);

        await tester.tap(find.text('Conductor particular'));
        await tester.pumpAndSettle();

        expect(find.text('Panel de conductor particular'), findsOneWidget);

        await tester.tap(find.text('Pasajero').last);
        await tester.pumpAndSettle();

        expect(find.text('Panel de pasajero'), findsOneWidget);
      },
    );

    testWidgets(
      'bloquea usuario sin aprobación y permite cargar los 5 certificados obligatorios',
      (tester) async {
        await _iniciarSesionComo(
          tester,
          correo: 'mateo@busveeret.co',
          contrasena: 'ClaveSegura2026!',
        );

        await tester.tap(find.text('Conductor particular'));
        await tester.pumpAndSettle();

        expect(find.text('Activa tu perfil de conductor particular'),
            findsOneWidget);

        await tester.ensureVisible(find.text('Subir certificados'));
        await tester.tap(find.text('Subir certificados'));
        await tester.pumpAndSettle();

        expect(find.text('Sube tus documentos de verificación'), findsOneWidget);

        // Adjuntar los 5 documentos obligatorios
        for (var i = 0; i < 5; i++) {
          final botonAdjuntar = find.text('Adjuntar').first;
          await tester.ensureVisible(botonAdjuntar);
          await tester.tap(botonAdjuntar);
          await tester.pumpAndSettle();
        }

        expect(find.text('5 de 5 listos'), findsOneWidget);

        await tester.ensureVisible(find.text('Enviar a revisión'));
        await tester.tap(find.text('Enviar a revisión'));
        await tester.pumpAndSettle();

        expect(find.text('Panel de pasajero'), findsOneWidget);
        expect(find.text('Certificados en revisión'), findsOneWidget);
      },
    );

    testWidgets(
      'muestra motivo de rechazo de SuperAdmin para reenvío de certificados',
      (tester) async {
        await _iniciarSesionComo(
          tester,
          correo: 'laura@busveeret.co',
          contrasena: 'ClaveSegura2026!',
        );

        expect(find.text('Solicitud rechazada por SuperAdmin'), findsOneWidget);
        expect(find.textContaining('SOAT cargado se encuentra vencido'),
            findsOneWidget);
        expect(find.text('Corregir y subir certificados'), findsOneWidget);
      },
    );
  });
}
