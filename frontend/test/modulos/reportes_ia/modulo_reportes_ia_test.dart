import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/pantallas/pantalla_conductor_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/pasajero/presentacion/pantallas/pantalla_chat_ia.dart';
import 'package:busveeret_app/modulos/pasajero/presentacion/pantallas/pantalla_pasajero_bus.dart';
import 'package:busveeret_app/modulos/reportes_ia/datos/repositorio_reportes_ia.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Módulo 04: Reportes Waze y Chat IA (Tareas 4.1 a 4.3)', () {
    testWidgets(
      'Conductor de Bus reporta anomalía en ruta y se publica de inmediato',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              proveedorRepositorioFlotaBus.overrideWithValue(
                RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
              ),
              proveedorRepositorioReportesIa.overrideWithValue(
                RepositorioReportesIaSimulado(retardoSimulado: Duration.zero),
              ),
            ],
            child: MaterialApp(
              theme: TemaBusveeret.cabinaOscura,
              home: PantallaConductorBus(
                relojActual: () => DateTime(2026, 12, 17, 10, 0),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Iniciar ruta'));
        await tester.tap(find.text('Iniciar ruta'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Reportar anomalía en ruta'));
        await tester.tap(find.text('Reportar anomalía en ruta'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Trancón fuerte'));
        await tester.pumpAndSettle();

        expect(
          find.text('Alerta activa en ruta: Trancón fuerte'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Pasajero reporta incidente estilo Waze y visualiza indicador de validación 5 min / 30 m',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              proveedorRepositorioFlotaBus.overrideWithValue(
                RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
              ),
              proveedorRepositorioReportesIa.overrideWithValue(
                RepositorioReportesIaSimulado(retardoSimulado: Duration.zero),
              ),
            ],
            child: MaterialApp(
              theme: TemaBusveeret.claro,
              home: const PantallaPasajeroBus(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Reportar incidente (Waze)'));
        await tester.tap(find.text('Reportar incidente (Waze)'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Bus detenido'));
        await tester.pumpAndSettle();

        expect(find.text('Alertas en esta ruta'), findsOneWidget);
        expect(find.text('Bus detenido'), findsOneWidget);
        expect(find.text('Validando (5 min / 30 m)'), findsOneWidget);
      },
    );

    testWidgets(
      'Chat IA responde con paradas reales y rechaza temas fuera de transporte',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              proveedorRepositorioReportesIa.overrideWithValue(
                RepositorioReportesIaSimulado(retardoSimulado: Duration.zero),
              ),
            ],
            child: MaterialApp(
              theme: TemaBusveeret.claro,
              home: const PantallaChatIaTransporte(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Consulta válida de transporte
        await tester.tap(find.text('¿Dónde tomo el bus hacia Universidades?'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Torre de Cali'), findsWidgets);

        // Consulta fuera de dominio -> rechazada por guardrail
        await tester.enterText(
          find.byType(TextField),
          'Dame una receta de pizza casera',
        );
        await tester.tap(find.text('Enviar'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Solo puedo ayudarte con dudas de transporte'),
          findsOneWidget,
        );
      },
    );
  });
}
