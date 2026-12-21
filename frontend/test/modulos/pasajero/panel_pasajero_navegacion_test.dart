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
    'navega entre Transporte (Bus y Particular), Social, Ofertas y Perfil en el panel del Pasajero',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            proveedorMostrarSplash.overrideWithValue(false),
            proveedorRepositorioAutenticacion.overrideWithValue(
              RepositorioAutenticacionSimulado(retardoSimulado: Duration.zero),
            ),
          ],
          child: const AplicacionBusveeret(),
        ),
      );
      await tester.pumpAndSettle();

      // Ingresar como Pasajero
      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), 'camila@busveeret.co');
      await tester.enterText(campos.at(1), 'ClaveSegura2026!');
      await tester.ensureVisible(find.text('Entrar como pasajero'));
      await tester.tap(find.text('Entrar como pasajero'));
      await tester.pumpAndSettle();

      // Verifica barra inferior con los 4 apartados
      expect(find.text('Transporte'), findsOneWidget);
      expect(find.text('Social'), findsOneWidget);
      expect(find.text('Ofertas'), findsOneWidget);
      expect(find.text('Perfil'), findsOneWidget);

      // Ir a Transporte y verificar opciones Bus y Particular
      await tester.tap(find.text('Transporte'));
      await tester.pumpAndSettle();
      expect(find.text('Elige cómo quieres moverte hoy.'), findsOneWidget);
      expect(find.text('Bus'), findsOneWidget);
      expect(find.text('Particular'), findsOneWidget);

      // Ir a Social
      await tester.tap(find.text('Social'));
      await tester.pumpAndSettle();
      expect(find.text('Para ti'), findsOneWidget);
      expect(find.text('@busveeret_cali'), findsOneWidget);

      // Ir a Ofertas y probar postulación
      await tester.tap(find.text('Ofertas'));
      await tester.pumpAndSettle();
      expect(find.text('Conductor de bus urbano'), findsOneWidget);
      await tester.tap(find.text('Postularme').first);
      await tester.pumpAndSettle();
      expect(find.text('Postulado'), findsOneWidget);
    },
  );
}
