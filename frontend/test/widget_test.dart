import 'package:busveeret_app/app/aplicacion_busveeret.dart';
import 'package:busveeret_app/app/rutas/enrutador_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'renderiza la bienvenida con Usuario y Empresa, y al tocar Usuario despliega las 3 opciones sobre el video',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: AplicacionBusveeret(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1300));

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
    await tester.pumpAndSettle();

    expect(find.text('Ingresa a tu ruta'), findsOneWidget);
  });

  testWidgets('renderiza la pantalla de acceso multi-rol con branding BusVeeret',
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
    expect(find.text('Conductor bus'), findsOneWidget);
  });
}
