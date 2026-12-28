import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/hoja_conductor.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/turnos_conductor.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Widget _construirPanel() {
  return ProviderScope(
    overrides: [
      proveedorRepositorioFlotaBus.overrideWithValue(
        RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
      ),
    ],
    child: MaterialApp(
      theme: TemaBusveeret.cabinaOscura,
      home: const PantallaDashboardEmpresa(),
    ),
  );
}

Future<void> _abrirConductores(WidgetTester tester) async {
  tester.view.physicalSize = const Size(430, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(_construirPanel());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Conductores'));
  await tester.pumpAndSettle();
}

Finder _camposHoja() => find.descendant(
  of: find.byType(HojaConductor),
  matching: find.byType(TextFormField),
);

Future<void> _tocar(WidgetTester tester, Finder objetivo) async {
  await tester.ensureVisible(objetivo);
  await tester.pumpAndSettle();
  await tester.tap(objetivo);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Turnos del conductor', () {
    const manana = TurnoHorario(horaInicio: '06:00', horaFin: '14:00');

    test('rechaza un turno que empieza y termina a la misma hora', () {
      final errores = TurnosConductor.validar(const [
        TurnoHorario(horaInicio: '08:00', horaFin: '08:00'),
      ]);
      expect(errores.single, isNotNull);
    });

    test('detecta turnos que se cruzan el mismo día', () {
      final errores = TurnosConductor.validar(const [
        manana,
        TurnoHorario(horaInicio: '13:00', horaFin: '20:00'),
      ]);
      expect(errores, [null, 'Se cruza con el turno 1.']);
    });

    test('permite turnos seguidos y turnos de días distintos', () {
      final errores = TurnosConductor.validar(const [
        TurnoHorario(horaInicio: '06:00', horaFin: '14:00', diaSemana: 0),
        TurnoHorario(horaInicio: '14:00', horaFin: '22:00', diaSemana: 0),
        TurnoHorario(horaInicio: '07:00', horaFin: '15:00', diaSemana: 5),
      ]);
      expect(errores, everyElement(isNull));
    });

    test(
      'un turno nocturno que cruza la medianoche choca con la madrugada',
      () {
        final errores = TurnosConductor.validar(const [
          TurnoHorario(horaInicio: '22:00', horaFin: '04:00'),
          TurnoHorario(horaInicio: '03:00', horaFin: '09:00'),
        ]);
        expect(errores.last, 'Se cruza con el turno 1.');
      },
    );

    test('la etiqueta indica el día cuando el turno no es diario', () {
      expect(TurnosConductor.etiqueta(manana), '06:00 – 14:00');
      expect(
        TurnosConductor.etiqueta(
          const TurnoHorario(
            horaInicio: '06:00',
            horaFin: '14:00',
            diaSemana: 5,
          ),
        ),
        '06:00 – 14:00 · Sáb',
      );
    });
  });

  group('Panel Empresa · Conductores', () {
    testWidgets('busca sin importar tildes y filtra por estado', (
      tester,
    ) async {
      await _abrirConductores(tester);

      expect(find.text('Jairo Ramírez'), findsOneWidget);
      expect(find.text('Óscar Valencia'), findsOneWidget);
      expect(find.text('Todos 2'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'oscar');
      await tester.pumpAndSettle();
      expect(find.text('Óscar Valencia'), findsOneWidget);
      expect(find.text('Jairo Ramírez'), findsNothing);

      await tester.enterText(find.byType(TextField).first, '99999');
      await tester.pumpAndSettle();
      expect(
        find.text('Ningún conductor coincide con la búsqueda.'),
        findsOneWidget,
      );
      await _tocar(tester, find.text('Ver todos los conductores'));
      expect(find.text('Jairo Ramírez'), findsOneWidget);

      await _tocar(tester, find.text('Inactivos 0'));
      expect(find.text('Jairo Ramírez'), findsNothing);
    });

    testWidgets('edita nombre y agrega un segundo turno', (tester) async {
      await _abrirConductores(tester);

      await tester.enterText(find.byType(TextField).first, 'Óscar');
      await tester.pumpAndSettle();
      await _tocar(tester, find.text('Editar'));

      expect(find.text('Editar conductor'), findsOneWidget);
      await tester.enterText(_camposHoja().first, 'Óscar Iván Valencia');
      await _tocar(tester, find.text('Agregar turno'));
      expect(find.text('Turno 2'), findsOneWidget);

      await _tocar(tester, find.text('Guardar cambios'));

      expect(find.byType(HojaConductor), findsNothing);
      expect(
        find.text('Cambios de Óscar Iván Valencia guardados.'),
        findsOneWidget,
      );
      expect(find.text('14:00 – 22:00'), findsOneWidget);
    });

    testWidgets('no guarda si los turnos se cruzan', (tester) async {
      await _abrirConductores(tester);

      await tester.enterText(find.byType(TextField).first, 'Óscar');
      await tester.pumpAndSettle();
      await _tocar(tester, find.text('Editar'));
      await _tocar(tester, find.text('Agregar turno'));
      await _tocar(tester, find.text('Agregar turno'));
      await _tocar(tester, find.text('Guardar cambios'));

      expect(find.text('Se cruza con el turno 2.'), findsOneWidget);
      expect(find.byType(HojaConductor), findsOneWidget);
    });

    testWidgets('muestra la cédula repetida dentro de la hoja', (tester) async {
      await _abrirConductores(tester);

      await _tocar(tester, find.text('Registrar conductor'));
      expect(find.text('Nuevo conductor'), findsOneWidget);

      await tester.enterText(_camposHoja().at(0), '1020304050');
      await tester.enterText(_camposHoja().at(1), 'Pedro Gómez');
      await _tocar(tester, find.text('Guardar conductor'));

      expect(
        find.text(
          'Ya existe un conductor registrado con esa cédula en tu empresa.',
        ),
        findsOneWidget,
      );
      expect(find.byType(HojaConductor), findsOneWidget);
    });

    testWidgets('desactiva un conductor y lo recupera con Deshacer', (
      tester,
    ) async {
      await _abrirConductores(tester);

      await _tocar(tester, find.text('Desactivar').first);
      expect(find.text('Inactivo'), findsOneWidget);
      expect(find.text('Inactivos 1'), findsOneWidget);

      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(find.text('Inactivo'), findsNothing);
      expect(find.text('Inactivos 0'), findsOneWidget);
    });
  });
}
