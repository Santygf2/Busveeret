import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/particulares/datos/repositorio_particulares.dart';
import 'package:busveeret_app/modulos/particulares/datos/selector_carnet_mascota.dart';
import 'package:busveeret_app/modulos/particulares/modelos/modelos_particulares.dart';
import 'package:busveeret_app/modulos/particulares/presentacion/pantallas/pantalla_conductor_particular.dart';
import 'package:busveeret_app/modulos/particulares/presentacion/pantallas/pantalla_pasajero_particular.dart';
import 'package:busveeret_app/modulos/particulares/presentacion/pantallas/pantalla_registro_mascota.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _SelectorCarnetPrueba implements SelectorCarnetMascota {
  @override
  Future<FotoCarnetLocal?> seleccionarFotoCarnet() async {
    return const FotoCarnetLocal(
      nombreArchivo: 'carnet_luna.jpg',
      bytes: [10, 20, 30, 40],
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Módulo 03: Viajes Particulares y Mascotas (Tareas 4.1 a 4.3)', () {
    test('PoliticaMascotas filtra correctamente por especie y tamaño máximo',
        () {
      const politica = PoliticaMascotas(
        aceptaMascotas: true,
        especiesPermitidas: [EspecieMascota.perro],
        tamanoMaximo: TamanoMascota.pequeno,
      );

      const perroPequeno = Mascota(
        id: 'm1',
        usuarioId: 'u1',
        nombre: 'Luna',
        especie: EspecieMascota.perro,
        raza: 'Poodle',
        tamano: TamanoMascota.pequeno,
        pesoKg: 5,
        urlCarnetVacunas: 'local://carnet.jpg',
      );
      const perroGrande = Mascota(
        id: 'm2',
        usuarioId: 'u1',
        nombre: 'Max',
        especie: EspecieMascota.perro,
        raza: 'Labrador',
        tamano: TamanoMascota.grande,
        pesoKg: 28,
        urlCarnetVacunas: 'local://carnet2.jpg',
      );

      expect(politica.esCompatibleCon(perroPequeno), isTrue);
      expect(politica.esCompatibleCon(perroGrande), isFalse);
    });

    testWidgets(
      'Conductor Particular acepta solicitud con descuento atómico y libera cupos al descender',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              proveedorRepositorioParticulares.overrideWithValue(
                RepositorioParticularesSimulado(retardoSimulado: Duration.zero),
              ),
            ],
            child: MaterialApp(
              theme: TemaBusveeret.claro,
              home: const PantallaConductorParticular(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cupos disponibles: 3 / 3'), findsOneWidget);
        expect(find.text('Solicitud res-201 (2 cupos)'), findsOneWidget);

        await tester.ensureVisible(find.text('Aceptar'));
        await tester.tap(find.text('Aceptar'));
        await tester.pumpAndSettle();

        expect(find.text('Cupos disponibles: 1 / 3'), findsOneWidget);
        expect(
          find.text('Registrar descenso (liberar cupos)'),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.text('Registrar descenso (liberar cupos)'),
        );
        await tester.tap(find.text('Registrar descenso (liberar cupos)'));
        await tester.pumpAndSettle();

        expect(find.text('Cupos disponibles: 3 / 3'), findsOneWidget);
      },
    );

    testWidgets(
      'Pasajero Particular bloquea búsqueda con mascota sin registro, permite registrarla y solicitar cupo',
      (tester) async {
        final router = GoRouter(
          initialLocation: '/pasajero/particulares',
          routes: [
            GoRoute(
              path: '/pasajero/particulares',
              builder: (_, _) => const PantallaPasajeroParticular(),
            ),
            GoRoute(
              path: '/mascotas/registrar',
              builder: (_, _) => const PantallaRegistroMascota(),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              proveedorRepositorioParticulares.overrideWithValue(
                RepositorioParticularesSimulado(retardoSimulado: Duration.zero),
              ),
              proveedorSelectorCarnetMascota.overrideWithValue(
                _SelectorCarnetPrueba(),
              ),
            ],
            child: MaterialApp.router(
              theme: TemaBusveeret.claro,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Activar "Viajo con mascota" sin tener mascota registrada -> bloquea y muestra botón
        await tester.tap(find.text('Viajo con mascota'));
        await tester.pumpAndSettle();

        expect(find.text('Registra tu mascota antes de buscar'), findsOneWidget);

        // Ir al formulario de registro de mascota
        await tester.ensureVisible(find.text('Registrar mascota con carnet'));
        await tester.tap(find.text('Registrar mascota con carnet'));
        await tester.pumpAndSettle();

        final campos = find.byType(TextFormField);
        await tester.enterText(campos.at(0), 'Luna');
        await tester.enterText(campos.at(1), 'Poodle');

        await tester.ensureVisible(find.text('Subir foto'));
        await tester.tap(find.text('Subir foto'));
        await tester.pumpAndSettle();

        expect(find.text('carnet_luna.jpg'), findsOneWidget);

        await tester.ensureVisible(find.text('Guardar mascota'));
        await tester.tap(find.text('Guardar mascota'));
        await tester.pumpAndSettle();

        // De vuelta en búsqueda: solo muestra KLM456 (pet-friendly), oculta XYZ789
        expect(find.textContaining('KLM456'), findsWidgets);
        expect(find.textContaining('XYZ789'), findsNothing);

        await tester.ensureVisible(find.text('Solicitar cupo'));
        await tester.tap(find.text('Solicitar cupo'));
        await tester.pumpAndSettle();

        expect(find.text('Seguimiento de solicitud'), findsOneWidget);
      },
    );
  });
}
