import 'package:busveeret_app/app/aplicacion_busveeret.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('renderiza la pantalla inicial de acceso multi-rol de Busveeret',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: AplicacionBusveeret(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Busveeret'), findsOneWidget);
    expect(find.text('Ingresa a tu ruta'), findsOneWidget);
    expect(find.text('Pasajero'), findsOneWidget);
    expect(find.text('Empresa'), findsOneWidget);
    expect(find.text('Conductor bus'), findsOneWidget);
  });
}
