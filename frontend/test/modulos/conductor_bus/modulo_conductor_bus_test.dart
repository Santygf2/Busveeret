import 'package:busveeret_app/app/rutas/rutas_app.dart';
import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/autenticacion/modelos/modelos_autenticacion.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/pantallas/pantalla_conductor_bus.dart';
import 'package:busveeret_app/modulos/conductor_bus/estado/controlador_cabina_conductor.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/indicador_fin_turno.dart';
import 'package:busveeret_app/modulos/conductor_bus/rutas_conductor_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:busveeret_app/nucleo/red/cliente_api.dart';
import 'package:busveeret_app/modulos/reportes_ia/datos/repositorio_reportes_ia.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Pruebas del módulo **Conductor Bus** (acceso a cabina y operación de ruta).
///
/// Todas corren en modo simulado: no necesitan PostgreSQL, Redis ni backend.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  /// Overrides comunes con repositorios simulados sin retardo.
  List<Override> crearOverridesSimulados({
    RepositorioFlotaBusSimulado? repositorioFlota,
  }) => [
    proveedorRepositorioAutenticacion.overrideWithValue(
      RepositorioAutenticacionSimulado(retardoSimulado: Duration.zero),
    ),
    proveedorRepositorioFlotaBus.overrideWithValue(
      repositorioFlota ??
          RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
    ),
    proveedorRepositorioReportesIa.overrideWithValue(
      RepositorioReportesIaSimulado(retardoSimulado: Duration.zero),
    ),
  ];

  group('Acceso a cabina (cédula + código de empresa)', () {
    /// Monta solo las rutas del módulo Conductor Bus, más una ruta de pasajero
    /// de relleno, para probar `rutas_conductor_bus.dart` de forma aislada.
    Future<void> montarAcceso(
      WidgetTester tester, {
      String rutaInicial = RutasApp.accesoConductorBus,
    }) async {
      await tester.binding.setSurfaceSize(const Size(430, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final enrutador = GoRouter(
        initialLocation: rutaInicial,
        routes: [
          ...rutasModuloConductorBus(),
          GoRoute(
            path: RutasApp.panelPasajero,
            builder: (_, _) => const Scaffold(body: Text('Panel pasajero')),
          ),
          GoRoute(
            path: RutasApp.acceso,
            builder: (_, _) => const Scaffold(body: Text('Acceso general')),
          ),
        ],
      );
      addTearDown(enrutador.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: crearOverridesSimulados(),
          child: MaterialApp.router(routerConfig: enrutador),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> ingresar(
      WidgetTester tester, {
      required String cedula,
      required String codigoEmpresa,
    }) async {
      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), cedula);
      await tester.enterText(campos.at(1), codigoEmpresa);
      await tester.ensureVisible(find.text('Ingresar a cabina'));
      await tester.tap(find.text('Ingresar a cabina'));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra el formulario de acceso a cabina', (tester) async {
      await montarAcceso(tester);

      expect(find.text('Acceso a cabina'), findsOneWidget);
      expect(find.text('Número de cédula'), findsOneWidget);
      expect(find.text('Código único de empresa'), findsOneWidget);
      expect(find.text('Ingresar a cabina'), findsOneWidget);
    });

    testWidgets('valida campos vacíos sin llamar al backend', (tester) async {
      await montarAcceso(tester);

      await ingresar(tester, cedula: '', codigoEmpresa: '');

      expect(find.text('Ingresa tu número de cédula.'), findsOneWidget);
      expect(
        find.text('Ingresa el código único que te entregó tu empresa.'),
        findsOneWidget,
      );
      expect(find.text('Cabina de turno'), findsNothing);
    });

    testWidgets('rechaza una cédula con menos de 6 dígitos', (tester) async {
      await montarAcceso(tester);

      await ingresar(tester, cedula: '123', codigoEmpresa: 'BUS-A1B2C3');

      expect(
        find.text('La cédula debe tener entre 6 y 10 dígitos.'),
        findsOneWidget,
      );
      expect(find.text('Cabina de turno'), findsNothing);
    });

    testWidgets('muestra error si la cédula y el código no coinciden', (
      tester,
    ) async {
      await montarAcceso(tester);

      await ingresar(tester, cedula: '1111111111', codigoEmpresa: 'BUS-A1B2C3');

      expect(
        find.text(
          'No encontramos un conductor con esa cédula y código de empresa.',
        ),
        findsOneWidget,
      );
      expect(find.text('Cabina de turno'), findsNothing);
    });

    testWidgets(
      'bloquea el acceso si la suscripción de la empresa no está activa',
      (tester) async {
        await montarAcceso(tester);

        await ingresar(
          tester,
          cedula: '1098765432',
          codigoEmpresa: 'BUS-PAGO01',
        );

        expect(
          find.textContaining('La suscripción de tu empresa no está activa'),
          findsOneWidget,
        );
        expect(find.text('Cabina de turno'), findsNothing);
      },
    );

    testWidgets('con credenciales válidas entra a la cabina del conductor', (
      tester,
    ) async {
      await montarAcceso(tester);

      await ingresar(tester, cedula: '1020304050', codigoEmpresa: 'BUS-A1B2C3');

      expect(find.text('Cabina de turno'), findsOneWidget);
      expect(find.text('En espera'), findsOneWidget);
      // Muestra la identidad real de la sesión, no datos inventados.
      expect(find.text('Jairo Ramírez · BUS-A1B2C3'), findsOneWidget);
    });

    testWidgets('sin sesión, entrar directo a la cabina redirige al acceso', (
      tester,
    ) async {
      await montarAcceso(tester, rutaInicial: RutasApp.panelConductorBus);

      expect(find.text('Acceso a cabina'), findsOneWidget);
      expect(find.text('Cabina de turno'), findsNothing);
    });
  });

  group('Cabina de turno (inicio, telemetría, anomalías y cierre)', () {
    Future<void> montarCabina(
      WidgetTester tester, {
      required DateTime ahora,
      RepositorioFlotaBusSimulado? repositorioFlota,
    }) async {
      await tester.binding.setSurfaceSize(const Size(430, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: crearOverridesSimulados(
            repositorioFlota: repositorioFlota,
          ),
          child: MaterialApp(
            theme: TemaBusveeret.cabinaOscura,
            home: PantallaConductorBus(relojActual: () => ahora),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tocar(WidgetTester tester, String texto) async {
      await tester.ensureVisible(find.text(texto));
      await tester.tap(find.text(texto));
      await tester.pumpAndSettle();
    }

    testWidgets('lista las rutas asignadas de la empresa', (tester) async {
      await montarCabina(tester, ahora: DateTime(2026, 12, 17, 10, 0));

      expect(find.text('Selecciona tu ruta asignada'), findsOneWidget);
      expect(find.text('Ruta E21 - Norte Sur'), findsOneWidget);
    });

    testWidgets('sin sesión no inventa una identidad de conductor', (
      tester,
    ) async {
      await montarCabina(tester, ahora: DateTime(2026, 12, 17, 10, 0));

      expect(find.text('Conductor de bus'), findsOneWidget);
      expect(find.textContaining('BUS-A1B2C3'), findsNothing);
    });

    testWidgets('bloquea el inicio antes de los 10 minutos previos al turno', (
      tester,
    ) async {
      // El conductor simulado tiene turno 05:00–22:00: a las 04:30 es muy temprano.
      await montarCabina(tester, ahora: DateTime(2026, 12, 17, 4, 30));

      expect(find.text('Inicio bloqueado por horario'), findsOneWidget);
      expect(
        find.textContaining('permite iniciar solo desde 10 minutos antes'),
        findsOneWidget,
      );

      await tocar(tester, 'Iniciar ruta');
      expect(find.text('Ruta en curso'), findsNothing);
    });

    testWidgets('permite iniciar dentro del margen de 10 minutos', (
      tester,
    ) async {
      // 04:52 está dentro del margen de 10 min antes del turno de las 05:00.
      await montarCabina(tester, ahora: DateTime(2026, 12, 17, 4, 52));

      expect(find.text('Horario autorizado'), findsOneWidget);
    });

    testWidgets(
      'bloquea el inicio si no alcanza a terminar antes del fin del turno',
      (tester) async {
        // A las 21:40 una ruta de 45 min terminaría después de las 22:00.
        await montarCabina(tester, ahora: DateTime(2026, 12, 17, 21, 40));

        expect(find.text('Inicio bloqueado por horario'), findsOneWidget);
        expect(find.textContaining('No alcanzas a terminar'), findsOneWidget);
      },
    );

    testWidgets('bloquea el inicio si el turno ya terminó', (tester) async {
      await montarCabina(tester, ahora: DateTime(2026, 12, 17, 23, 0));

      expect(find.text('Inicio bloqueado por horario'), findsOneWidget);
      expect(find.textContaining('ya finalizó'), findsOneWidget);
    });

    testWidgets('inicia ruta, emite pulsos GPS y finaliza el recorrido', (
      tester,
    ) async {
      final repositorio = RepositorioFlotaBusSimulado(
        retardoSimulado: Duration.zero,
      );
      await montarCabina(
        tester,
        ahora: DateTime(2026, 12, 17, 10, 0),
        repositorioFlota: repositorio,
      );

      await tocar(tester, 'Iniciar ruta');

      expect(find.text('Ruta en curso'), findsOneWidget);
      expect(find.text('Transmitiendo GPS'), findsOneWidget);
      expect(await repositorio.obtenerViajeActivoConductor(), isNotNull);

      final viajeInicial = await repositorio.obtenerViajeActivoConductor();
      await tocar(tester, 'Enviar ubicación ahora');
      final viajeTrasPulso = await repositorio.obtenerViajeActivoConductor();
      expect(viajeTrasPulso!.latitud, isNot(viajeInicial!.latitud));

      await tocar(tester, 'Finalizar ruta');

      expect(find.text('Cabina de turno'), findsOneWidget);
      expect(find.text('En espera'), findsOneWidget);
      expect(
        find.text('Ruta finalizada. Difusión GPS detenida.'),
        findsOneWidget,
      );
      expect(await repositorio.obtenerViajeActivoConductor(), isNull);
    });

    testWidgets('reporta una anomalía en ruta y confirma la publicación', (
      tester,
    ) async {
      await montarCabina(tester, ahora: DateTime(2026, 12, 17, 10, 0));

      await tocar(tester, 'Iniciar ruta');
      await tocar(tester, 'Reportar anomalía en ruta');

      expect(find.text('Reportar anomalía en ruta'), findsNWidgets(2));
      await tocar(tester, 'Trancón fuerte');

      expect(
        find.text('Anomalía publicada de inmediato: Trancón fuerte.'),
        findsOneWidget,
      );
      expect(find.text('Ruta en curso'), findsOneWidget);
    });

    testWidgets('recupera el viaje en curso al volver a abrir la cabina', (
      tester,
    ) async {
      final repositorio = RepositorioFlotaBusSimulado(
        retardoSimulado: Duration.zero,
      );
      await repositorio.iniciarViajeConductor(
        rutaId: 'ruta-e21',
        latitudInicial: 3.4850,
        longitudInicial: -76.5120,
        turnosConductor: await repositorio.obtenerTurnosConductorActual(
          '1020304050',
        ),
        ahora: DateTime(2026, 12, 17, 10, 0),
      );

      await montarCabina(
        tester,
        ahora: DateTime(2026, 12, 17, 10, 5),
        repositorioFlota: repositorio,
      );

      expect(find.text('Ruta en curso'), findsOneWidget);
      expect(find.text('Transmitiendo GPS'), findsOneWidget);
    });
  });

  group('Fin de turno y desvíos en ruta', () {
    /// Repositorio simulado con la ruta E21 ya iniciada a la hora [inicio].
    Future<RepositorioFlotaBusSimulado> crearRepositorioEnRuta(
      DateTime inicio,
    ) async {
      final repositorio = RepositorioFlotaBusSimulado(
        retardoSimulado: Duration.zero,
      );
      await repositorio.iniciarViajeConductor(
        rutaId: 'ruta-e21',
        latitudInicial: 3.4850,
        longitudInicial: -76.5120,
        turnosConductor: await repositorio.obtenerTurnosConductorActual(
          '1020304050',
        ),
        ahora: inicio,
      );
      return repositorio;
    }

    Future<void> montarCabinaEnRuta(
      WidgetTester tester, {
      required RepositorioFlotaBusSimulado repositorio,
      required DateTime ahora,
    }) async {
      await tester.binding.setSurfaceSize(const Size(430, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: crearOverridesSimulados(repositorioFlota: repositorio),
          child: MaterialApp(
            theme: TemaBusveeret.cabinaOscura,
            home: PantallaConductorBus(relojActual: () => ahora),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    test('formatea el tiempo restante del turno', () {
      expect(
        IndicadorFinTurno.formatearRestante(
          const Duration(hours: 2, minutes: 15),
        ),
        '2 h 15 min',
      );
      expect(
        IndicadorFinTurno.formatearRestante(const Duration(hours: 3)),
        '3 h',
      );
      expect(
        IndicadorFinTurno.formatearRestante(const Duration(minutes: 8)),
        '8 min',
      );
      expect(
        IndicadorFinTurno.formatearRestante(const Duration(seconds: 40)),
        'menos de 1 min',
      );
    });

    testWidgets('muestra cuánto falta para terminar el turno', (tester) async {
      // Turno simulado 05:00–22:00: a las 10:00 faltan 12 horas.
      final repositorio = await crearRepositorioEnRuta(
        DateTime(2026, 12, 17, 10, 0),
      );
      await montarCabinaEnRuta(
        tester,
        repositorio: repositorio,
        ahora: DateTime(2026, 12, 17, 10, 0),
      );

      expect(find.text('Fin de turno en'), findsOneWidget);
      expect(find.text('12 h'), findsOneWidget);
    });

    testWidgets('avisa cuando el turno está por terminar', (tester) async {
      final repositorio = await crearRepositorioEnRuta(
        DateTime(2026, 12, 17, 21, 0),
      );
      await montarCabinaEnRuta(
        tester,
        repositorio: repositorio,
        ahora: DateTime(2026, 12, 17, 21, 50),
      );

      expect(find.text('Tu turno está por terminar'), findsOneWidget);
      expect(find.text('10 min'), findsOneWidget);
      expect(find.text('Prepárate para finalizar la ruta.'), findsOneWidget);
    });

    testWidgets('indica que el turno terminó y pide finalizar la ruta', (
      tester,
    ) async {
      final repositorio = await crearRepositorioEnRuta(
        DateTime(2026, 12, 17, 21, 0),
      );
      await montarCabinaEnRuta(
        tester,
        repositorio: repositorio,
        ahora: DateTime(2026, 12, 17, 22, 5),
      );

      expect(find.text('Turno terminado'), findsOneWidget);
      expect(find.text('Finaliza la ruta'), findsOneWidget);
    });

    testWidgets(
      'al actualizar la ruta muestra el desvío activado por la empresa',
      (tester) async {
        final repositorio = await crearRepositorioEnRuta(
          DateTime(2026, 12, 17, 10, 0),
        );
        await montarCabinaEnRuta(
          tester,
          repositorio: repositorio,
          ahora: DateTime(2026, 12, 17, 10, 5),
        );
        expect(find.textContaining('Desvío activo'), findsNothing);

        // La empresa activa un desvío mientras el bus está en ruta.
        await repositorio.configurarDesvio(
          rutaId: 'ruta-e21',
          activo: true,
          motivo: 'Cierre vial Calle 5',
        );

        await tester.ensureVisible(find.text('Actualizar ruta'));
        await tester.tap(find.text('Actualizar ruta'));
        await tester.pumpAndSettle();

        expect(
          find.text('Tu empresa activó un desvío: Cierre vial Calle 5.'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Desvío activo: Cierre vial Calle 5. Sigue el trazado resaltado en el mapa.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('avisa cuando la empresa retira el desvío', (tester) async {
      final repositorio = await crearRepositorioEnRuta(
        DateTime(2026, 12, 17, 10, 0),
      );
      await repositorio.configurarDesvio(
        rutaId: 'ruta-e21',
        activo: true,
        motivo: 'Cierre vial Calle 5',
      );
      await montarCabinaEnRuta(
        tester,
        repositorio: repositorio,
        ahora: DateTime(2026, 12, 17, 10, 5),
      );
      expect(find.textContaining('Desvío activo'), findsOneWidget);

      await repositorio.configurarDesvio(
        rutaId: 'ruta-e21',
        activo: false,
        motivo: '',
      );
      await tester.ensureVisible(find.text('Actualizar ruta'));
      await tester.tap(find.text('Actualizar ruta'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Tu empresa retiró el desvío. Vuelves al recorrido habitual.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Desvío activo'), findsNothing);
    });

    testWidgets('al actualizar sin cambios lo informa', (tester) async {
      final repositorio = await crearRepositorioEnRuta(
        DateTime(2026, 12, 17, 10, 0),
      );
      await montarCabinaEnRuta(
        tester,
        repositorio: repositorio,
        ahora: DateTime(2026, 12, 17, 10, 5),
      );

      await tester.ensureVisible(find.text('Actualizar ruta'));
      await tester.tap(find.text('Actualizar ruta'));
      await tester.pumpAndSettle();

      expect(find.text('Tu ruta no tiene cambios.'), findsOneWidget);
    });

    testWidgets(
      'detecta el desvío sola, sin tocar nada, al pasar el intervalo',
      (tester) async {
        final repositorio = await crearRepositorioEnRuta(
          DateTime(2026, 12, 17, 10, 0),
        );
        await montarCabinaEnRuta(
          tester,
          repositorio: repositorio,
          ahora: DateTime(2026, 12, 17, 10, 5),
        );

        await repositorio.configurarDesvio(
          rutaId: 'ruta-e21',
          activo: true,
          motivo: 'Marcha en la Avenida Sexta',
        );
        await tester.pump(intervaloActualizacionRuta);
        await tester.pumpAndSettle();

        expect(
          find.text('Tu empresa activó un desvío: Marcha en la Avenida Sexta.'),
          findsOneWidget,
        );
        expect(find.textContaining('Desvío activo'), findsOneWidget);
      },
    );
  });

  group('Rutas, paradas, errores y cierre de sesión', () {
    Future<void> montar(
      WidgetTester tester, {
      required RepositorioFlotaBusSimulado repositorio,
      SesionActiva? sesion,
      DateTime? ahora,
    }) async {
      await tester.binding.setSurfaceSize(const Size(430, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final momento = ahora ?? DateTime(2026, 12, 17, 10, 0);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...crearOverridesSimulados(repositorioFlota: repositorio),
            if (sesion != null)
              proveedorSesion.overrideWith(() => _SesionFija(sesion)),
          ],
          child: MaterialApp(
            theme: TemaBusveeret.cabinaOscura,
            home: PantallaConductorBus(relojActual: () => momento),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('solo ofrece las rutas asignadas al conductor en sesión', (
      tester,
    ) async {
      await montar(
        tester,
        repositorio: RepositorioFlotaBusSimulado(
          retardoSimulado: Duration.zero,
        ),
        sesion: _sesionConductor(conductorId: 'cb-001'),
      );

      expect(find.text('Ruta E21 - Norte Sur'), findsOneWidget);
      expect(find.text('Ruta P10 - Centro Sur'), findsNothing);
      expect(
        find.textContaining('aún no te asigna una ruta fija'),
        findsNothing,
      );
    });

    testWidgets(
      'sin ruta fija muestra todas las rutas de la empresa y lo explica',
      (tester) async {
        await montar(
          tester,
          repositorio: RepositorioFlotaBusSimulado(
            retardoSimulado: Duration.zero,
          ),
          sesion: _sesionConductor(conductorId: 'cb-sin-ruta'),
        );

        expect(find.text('Ruta E21 - Norte Sur'), findsOneWidget);
        expect(find.text('Ruta P10 - Centro Sur'), findsOneWidget);
        expect(
          find.text(
            'Tu empresa aún no te asigna una ruta fija. Elige una de sus rutas activas.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('si la empresa no tiene rutas lo dice y no deja iniciar', (
      tester,
    ) async {
      await montar(tester, repositorio: _RepositorioSinRutas());

      expect(find.text('No hay rutas para iniciar'), findsOneWidget);
      await tester.ensureVisible(find.text('Iniciar ruta'));
      await tester.tap(find.text('Iniciar ruta'));
      await tester.pumpAndSettle();
      expect(find.text('Ruta en curso'), findsNothing);
    });

    testWidgets('si falla la carga ofrece volver a cargar y se recupera', (
      tester,
    ) async {
      final repositorio = _RepositorioQueFallaUnaVez();
      await montar(tester, repositorio: repositorio);

      expect(
        find.text('Sin conexión con el servidor de flota.'),
        findsOneWidget,
      );
      expect(find.text('Selecciona tu ruta asignada'), findsNothing);

      await tester.tap(find.text('Volver a cargar'));
      await tester.pumpAndSettle();

      expect(find.text('Sin conexión con el servidor de flota.'), findsNothing);
      expect(find.text('Selecciona tu ruta asignada'), findsOneWidget);
      expect(find.text('Ruta E21 - Norte Sur'), findsOneWidget);
    });

    testWidgets(
      'con la ruta en curso muestra su nombre y las paradas autorizadas',
      (tester) async {
        await montar(
          tester,
          repositorio: RepositorioFlotaBusSimulado(
            retardoSimulado: Duration.zero,
          ),
        );
        await tester.ensureVisible(find.text('Iniciar ruta'));
        await tester.tap(find.text('Iniciar ruta'));
        await tester.pumpAndSettle();

        expect(find.text('Ruta E21 - Norte Sur'), findsOneWidget);
        expect(find.text('Terminal Menga a Universidades'), findsOneWidget);
        expect(find.text('Paradas autorizadas'), findsOneWidget);
        expect(find.text('Estación Menga'), findsOneWidget);
        expect(find.text('Torre de Cali'), findsOneWidget);
        // El bus arranca en Estación Menga; la próxima es Torre de Cali.
        final filaMenga = find.ancestor(
          of: find.text('Estación Menga'),
          matching: find.byType(Row),
        );
        expect(
          find.descendant(
            of: filaMenga.first,
            matching: find.text('Estás aquí'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('advierte antes de cerrar sesión con la ruta en curso', (
      tester,
    ) async {
      await montar(
        tester,
        repositorio: RepositorioFlotaBusSimulado(
          retardoSimulado: Duration.zero,
        ),
      );
      await tester.ensureVisible(find.text('Iniciar ruta'));
      await tester.tap(find.text('Iniciar ruta'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Cerrar sesión'));
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();

      expect(find.text('Tienes una ruta en curso'), findsOneWidget);

      await tester.tap(find.text('Seguir en cabina'));
      await tester.pumpAndSettle();

      expect(find.text('Tienes una ruta en curso'), findsNothing);
      expect(find.text('Ruta en curso'), findsOneWidget);
    });
  });

  group('Navegación del módulo con sesión', () {
    testWidgets(
      'con sesión iniciada, volver al acceso lleva directo a la cabina '
      'y cerrar sesión sin ruta en curso sale al acceso general',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 1800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final enrutador = GoRouter(
          initialLocation: RutasApp.accesoConductorBus,
          routes: [
            ...rutasModuloConductorBus(),
            GoRoute(
              path: RutasApp.acceso,
              builder: (_, _) => const Scaffold(body: Text('Acceso general')),
            ),
          ],
        );
        addTearDown(enrutador.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: crearOverridesSimulados(),
            child: MaterialApp.router(routerConfig: enrutador),
          ),
        );
        await tester.pumpAndSettle();

        final campos = find.byType(TextFormField);
        await tester.enterText(campos.at(0), '1020304050');
        await tester.enterText(campos.at(1), 'BUS-A1B2C3');
        await tester.ensureVisible(find.text('Ingresar a cabina'));
        await tester.tap(find.text('Ingresar a cabina'));
        await tester.pumpAndSettle();
        expect(find.text('Cabina de turno'), findsOneWidget);

        // Con sesión activa, el acceso a cabina redirige a la cabina.
        enrutador.go(RutasApp.accesoConductorBus);
        await tester.pumpAndSettle();
        expect(find.text('Cabina de turno'), findsOneWidget);
        expect(find.text('Acceso a cabina'), findsNothing);

        // Sin ruta en curso, cerrar sesión sale directo (sin advertencia).
        await tester.ensureVisible(find.text('Cerrar sesión'));
        await tester.tap(find.text('Cerrar sesión'));
        await tester.pumpAndSettle();

        expect(find.text('Acceso general'), findsOneWidget);
      },
    );
  });

  group('Sincronización con el servidor y dobles toques', () {
    Future<void> montarYIniciar(
      WidgetTester tester,
      RepositorioFlotaBusSimulado repositorio,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: crearOverridesSimulados(repositorioFlota: repositorio),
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
    }

    testWidgets('si la ruta ya estaba en curso en el servidor, la recupera', (
      tester,
    ) async {
      await montarYIniciar(tester, _RepositorioViajeYaIniciado());

      expect(find.text('Ruta en curso'), findsOneWidget);
      expect(
        find.text(
          'Ya tenías una ruta en curso. La recuperamos para que la continúes.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('si la ruta ya estaba finalizada en el servidor, la suelta', (
      tester,
    ) async {
      await montarYIniciar(tester, _RepositorioViajeCerradoEnServidor());
      expect(find.text('Ruta en curso'), findsOneWidget);

      await tester.ensureVisible(find.text('Finalizar ruta'));
      await tester.tap(find.text('Finalizar ruta'));
      await tester.pumpAndSettle();

      expect(find.text('Cabina de turno'), findsOneWidget);
      expect(
        find.text('Esta ruta ya estaba finalizada. Puedes iniciar una nueva.'),
        findsOneWidget,
      );
      expect(find.text('Iniciar ruta'), findsOneWidget);
    });

    testWidgets('usa palabras claras para la ubicación enviada', (
      tester,
    ) async {
      await montarYIniciar(
        tester,
        RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
      );

      expect(find.text('Ubicaciones enviadas'), findsOneWidget);
      expect(find.text('Enviar ubicación ahora'), findsOneWidget);
      expect(find.textContaining('GTFS'), findsNothing);
    });

    test(
      'ignora un segundo toque mientras otra acción está en curso',
      () async {
        final contenedor = ProviderContainer(
          overrides: crearOverridesSimulados(
            repositorioFlota: RepositorioFlotaBusSimulado(
              retardoSimulado: const Duration(milliseconds: 30),
            ),
          ),
        );
        addTearDown(contenedor.dispose);
        final suscripcion = contenedor.listen(
          proveedorCabinaConductor,
          (_, _) {},
        );
        addTearDown(suscripcion.close);
        final controlador = contenedor.read(proveedorCabinaConductor.notifier);

        await controlador.cargarCabina();
        await controlador.iniciarRuta(ahora: DateTime(2026, 12, 17, 10, 0));
        expect(contenedor.read(proveedorCabinaConductor).enRuta, isTrue);

        final resultados = await Future.wait([
          controlador.finalizarRuta(ahora: DateTime(2026, 12, 17, 11, 0)),
          controlador.finalizarRuta(ahora: DateTime(2026, 12, 17, 11, 0)),
        ]);

        expect(resultados, [isTrue, isFalse]);
        expect(contenedor.read(proveedorCabinaConductor).enRuta, isFalse);
        expect(contenedor.read(proveedorCabinaConductor).error, isNull);
      },
    );
  });
}

/// Sesión de Conductor de Bus fija para pruebas.
SesionActiva _sesionConductor({required String conductorId}) {
  return SesionActiva(
    rolActivo: RolUsuario.conductorBus,
    tokens: const ParTokens(
      tokenAcceso: 'token-prueba',
      tokenRefresco: 'refresco-prueba',
      expiraEnSegundos: 3600,
    ),
    conductorBus: ConductorBusAutenticado(
      conductorId: conductorId,
      nombre: 'Conductor de prueba',
      cedula: '1020304050',
      empresaId: 'emp-001',
      codigoEmpresa: 'BUS-A1B2C3',
    ),
  );
}

/// Controlador de sesión que arranca con una sesión ya iniciada.
class _SesionFija extends ControladorSesion {
  _SesionFija(this._sesion);

  final SesionActiva _sesion;

  @override
  SesionActiva? build() => _sesion;
}

/// Repositorio de flota sin rutas activas.
class _RepositorioSinRutas extends RepositorioFlotaBusSimulado {
  _RepositorioSinRutas() : super(retardoSimulado: Duration.zero);

  @override
  Future<List<RutaBus>> listarRutas() async => const [];
}

/// Repositorio que falla la primera carga de rutas y luego responde normal.
class _RepositorioQueFallaUnaVez extends RepositorioFlotaBusSimulado {
  _RepositorioQueFallaUnaVez() : super(retardoSimulado: Duration.zero);

  bool _yaFallo = false;

  @override
  Future<List<RutaBus>> listarRutas() async {
    if (!_yaFallo) {
      _yaFallo = true;
      throw const ExcepcionApi(
        mensaje: 'Sin conexión con el servidor de flota.',
        codigoEstado: 503,
      );
    }
    return super.listarRutas();
  }
}

/// Simula que la ruta ya se había iniciado desde otro dispositivo: el servidor
/// responde 409 `VIAJE_YA_EN_CURSO` y luego devuelve ese viaje como activo.
class _RepositorioViajeYaIniciado extends RepositorioFlotaBusSimulado {
  _RepositorioViajeYaIniciado() : super(retardoSimulado: Duration.zero);

  @override
  Future<ViajeBusActivo> iniciarViajeConductor({
    required String rutaId,
    required double latitudInicial,
    required double longitudInicial,
    required List<TurnoHorario> turnosConductor,
    DateTime? ahora,
  }) async {
    await super.iniciarViajeConductor(
      rutaId: rutaId,
      latitudInicial: latitudInicial,
      longitudInicial: longitudInicial,
      turnosConductor: turnosConductor,
      ahora: ahora,
    );
    throw const ExcepcionApi(
      mensaje: 'Ya tienes una ruta en curso. Debes finalizarla antes de iniciar otra.',
      codigoEstado: 409,
      codigoInterno: 'VIAJE_YA_EN_CURSO',
    );
  }
}

/// Simula que el viaje ya fue cerrado en el servidor: finalizar responde 404.
class _RepositorioViajeCerradoEnServidor extends RepositorioFlotaBusSimulado {
  _RepositorioViajeCerradoEnServidor() : super(retardoSimulado: Duration.zero);

  @override
  Future<ViajeBusActivo> finalizarViajeConductor() async {
    throw const ExcepcionApi(
      mensaje: 'No tienes un viaje activo para finalizar.',
      codigoEstado: 404,
      codigoInterno: 'SIN_VIAJE_ACTIVO',
    );
  }
}
