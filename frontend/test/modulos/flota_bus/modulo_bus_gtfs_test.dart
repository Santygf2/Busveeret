import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/pantallas/pantalla_conductor_bus.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/mapa_flota_empresa.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/presentacion/widgets/mapa_busveeret_osm.dart';
import 'package:busveeret_app/modulos/pasajero/dominio/motor_alertas_voz_bus.dart';
import 'package:busveeret_app/modulos/pasajero/presentacion/pantallas/pantalla_pasajero_bus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Reglas de negocio Módulo 02 (Turno y Voz)', () {
    test('ValidadorTurnoConductor permite 10 min antes y bloquea si no alcanza a terminar',
        () {
      const turnos = [TurnoHorario(horaInicio: '06:00', horaFin: '14:00')];

      // 05:45 -> demasiado temprano (> 10 min antes)
      final muyTemprano = ValidadorTurnoConductor.evaluar(
        turnos: turnos,
        duracionEstimadaMin: 50,
        ahora: DateTime(2026, 12, 17, 5, 45),
      );
      expect(muyTemprano.permitido, isFalse);

      // 05:52 -> permitido (dentro del margen de 10 min antes)
      final enMargen = ValidadorTurnoConductor.evaluar(
        turnos: turnos,
        duracionEstimadaMin: 60,
        ahora: DateTime(2026, 12, 17, 5, 52),
      );
      expect(enMargen.permitido, isTrue);

      // 13:30 con ruta de 50 min -> bloqueado (terminaría 14:20 > 14:00)
      final noAlcanza = ValidadorTurnoConductor.evaluar(
        turnos: turnos,
        duracionEstimadaMin: 50,
        ahora: DateTime(2026, 12, 17, 13, 30),
      );
      expect(noAlcanza.permitido, isFalse);
      expect(noAlcanza.mensaje, contains('No alcanzas a terminar'));
    });

    test('MotorAlertasVozBus dispara 5, 3 y 1 min sin repetir el mismo umbral por bus',
        () async {
      final reproductor = ReproductorAudioVozRegistro();
      final motor = MotorAlertasVozBus(reproductor: reproductor);

      final a5 = await motor.evaluarEta(
        viajeId: 'viaje-1',
        nombreRuta: 'Ruta E21',
        etaMinutos: 4.9,
      );
      final a5Rep = await motor.evaluarEta(
        viajeId: 'viaje-1',
        nombreRuta: 'Ruta E21',
        etaMinutos: 4.5,
      );
      final a3 = await motor.evaluarEta(
        viajeId: 'viaje-1',
        nombreRuta: 'Ruta E21',
        etaMinutos: 2.8,
      );
      final a1 = await motor.evaluarEta(
        viajeId: 'viaje-1',
        nombreRuta: 'Ruta E21',
        etaMinutos: 0.7,
      );

      expect(a5?.umbral, UmbralAlertaVoz.cincoMinutos);
      expect(a5Rep, isNull);
      expect(a3?.umbral, UmbralAlertaVoz.tresMinutos);
      expect(a1?.umbral, UmbralAlertaVoz.unMinuto);
      expect(reproductor.historial.length, 3);
    });

    test('EstiloMapaOsm genera estilo JSON OpenStreetMap válido para MapLibre GL',
        () {
      final json = EstiloMapaOsm.generarEstiloRasterJson();
      expect(json, contains('tile.openstreetmap.org'));
      expect(json, contains('OpenStreetMap'));
    });
  });

  group('Pantallas Flutter UI Módulo 02 (Tareas 4.2 a 4.5)', () {
    testWidgets('Panel de Empresa abre con la flota compartida y su mapa',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            proveedorRepositorioFlotaBus.overrideWithValue(
              RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
            ),
          ],
          child: MaterialApp(
            theme: TemaBusveeret.claro,
            home: const PantallaDashboardEmpresa(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Los textos y flujos del panel se prueban en test/modulos/empresa/.
      expect(find.byType(PantallaDashboardEmpresa), findsOneWidget);
      expect(find.byType(MapaFlotaEmpresa), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('RepositorioFlotaBus publica y retira un desvío con sus paradas',
        () async {
      final repositorio =
          RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero);
      final ruta = (await repositorio.listarRutas()).first;
      const parada = ParadaBus(
        nombre: 'Parada temporal',
        latitud: 3.42,
        longitud: -76.53,
        orden: 1,
      );

      final desviada = await repositorio.configurarDesvio(
        rutaId: ruta.id,
        activo: true,
        motivo: 'Obras',
        paradasAlternas: const [parada],
      );
      expect(desviada.desvioActivo!.paradasAlternas, [parada]);

      final habitual = await repositorio.configurarDesvio(
        rutaId: ruta.id,
        activo: false,
        motivo: '',
      );
      expect(habitual.tieneDesvioActivo, isFalse);
    });

    testWidgets('Conductor de Bus inicia ruta en turno válido, emite GPS y finaliza',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            proveedorRepositorioFlotaBus.overrideWithValue(
              RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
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

      expect(find.text('Horario autorizado'), findsOneWidget);

      await tester.ensureVisible(find.text('Iniciar ruta'));
      await tester.tap(find.text('Iniciar ruta'));
      await tester.pumpAndSettle();

      expect(find.text('Ruta en curso'), findsOneWidget);
      expect(find.text('Transmitiendo GPS'), findsOneWidget);

      await tester.ensureVisible(find.text('Finalizar ruta'));
      await tester.tap(find.text('Finalizar ruta'));
      await tester.pumpAndSettle();

      expect(find.text('Cabina de turno'), findsOneWidget);
    });

    testWidgets('Pasajero Bus busca destino, ve paradas oficiales y dispara alertas de voz',
        (tester) async {
      final reproductor = ReproductorAudioVozRegistro();
      final motor = MotorAlertasVozBus(reproductor: reproductor);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            proveedorRepositorioFlotaBus.overrideWithValue(
              RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
            ),
          ],
          child: MaterialApp(
            theme: TemaBusveeret.claro,
            home: PantallaPasajeroBus(motorVoz: motor),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ruta E21 - Norte Sur'), findsOneWidget);
      expect(find.text('Paradas autorizadas'), findsOneWidget);
      expect(find.textContaining('Bus pasa en 5 minutos'), findsOneWidget);

      // Simular avance -> cruza 3 min
      await tester.ensureVisible(
        find.text('Simular avance del bus (probar voz)'),
      );
      await tester.tap(find.text('Simular avance del bus (probar voz)'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Bus pasa en 3 minutos'), findsOneWidget);

      // Simular avance -> cruza < 1 min
      await tester.tap(find.text('Simular avance del bus (probar voz)'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('El bus llegará en menos de un minuto'),
        findsOneWidget,
      );
      expect(reproductor.historial.length, 3);
    });
  });
}
