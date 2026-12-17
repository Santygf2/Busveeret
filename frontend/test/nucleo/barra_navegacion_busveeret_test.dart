import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/autenticacion/presentacion/pantallas/cascaron_pasajero_busveeret.dart';
import 'package:busveeret_app/nucleo/widgets/barra_navegacion_busveeret.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _DemoBarraNavegacion extends StatefulWidget {
  const _DemoBarraNavegacion();

  @override
  State<_DemoBarraNavegacion> createState() => _DemoBarraNavegacionState();
}

class _DemoBarraNavegacionState extends State<_DemoBarraNavegacion> {
  int _indice = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Text('Apartado activo: ${destinosNavegacionPasajero[_indice].etiqueta}'),
      ),
      bottomNavigationBar: BarraNavegacionBusveeret(
        destinos: destinosNavegacionPasajero,
        indiceActual: _indice,
        alSeleccionar: (nuevo) => setState(() => _indice = nuevo),
      ),
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('BarraNavegacionBusveeret', () {
    testWidgets(
      'renderiza los 5 apartados de Pasajero y cambia de índice al tocar destinos cercanos y lejanos',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaBusveeret.cabinaOscura,
            home: const _DemoBarraNavegacion(),
          ),
        );
        await tester.pumpAndSettle();

        // Verifica los 5 apartados principales
        expect(find.text('Buses'), findsOneWidget);
        expect(find.text('Particular'), findsOneWidget);
        expect(find.text('Asistente IA'), findsOneWidget);
        expect(find.text('Alertas'), findsOneWidget);
        expect(find.text('Perfil'), findsOneWidget);
        expect(find.text('Apartado activo: Buses'), findsOneWidget);

        // Cambio a pestaña adyacente (Particular)
        await tester.tap(find.text('Particular'));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect(find.text('Apartado activo: Particular'), findsOneWidget);

        // Cambio a pestaña lejana (Perfil)
        await tester.tap(find.text('Perfil'));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect(find.text('Apartado activo: Perfil'), findsOneWidget);

        // Cambio al centro (Asistente IA)
        await tester.tap(find.text('Asistente IA'));
        await tester.pumpAndSettle();
        expect(find.text('Apartado activo: Asistente IA'), findsOneWidget);
      },
    );

    testWidgets('renderiza correctamente en tema claro sin desbordamientos',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaBusveeret.claro,
          home: const _DemoBarraNavegacion(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Alertas'));
      await tester.pumpAndSettle();
      expect(find.text('Apartado activo: Alertas'), findsOneWidget);
    });
  });
}
