import 'package:busveeret_app/app/aplicacion_busveeret.dart';
import 'package:busveeret_app/app/rutas/enrutador_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('renderiza el Splash oficial de BusVeeret y permite omitir hacia acceso',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: AplicacionBusveeret(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('BusVeeret'), findsOneWidget);
    expect(find.text('Omitir'), findsOneWidget);

    await tester.tap(find.text('Omitir'));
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
