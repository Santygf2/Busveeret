import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/conductor_bus/estado/controlador_cabina_conductor.dart';
import 'package:busveeret_app/modulos/conductor_bus/estado/progreso_paradas.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/pantallas/pantalla_conductor_bus.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/aviso_error_cabina.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/aviso_informativo_cabina.dart';
import 'package:busveeret_app/modulos/conductor_bus/presentacion/widgets/boton_operacion_cabina.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:busveeret_app/modulos/reportes_ia/datos/repositorio_reportes_ia.dart';
import 'package:busveeret_app/nucleo/red/cliente_api.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late DateTime reloj;

  setUp(() => reloj = DateTime(2026, 12, 17, 10, 0));

  Future<void> montar(
    WidgetTester tester, {
    RepositorioFlotaBusSimulado? repositorio,
    Size tamano = const Size(430, 2200),
    double escalaTexto = 1,
  }) async {
    await tester.binding.setSurfaceSize(tamano);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          proveedorRepositorioFlotaBus.overrideWithValue(
            repositorio ??
                RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
          ),
          proveedorRepositorioReportesIa.overrideWithValue(
            RepositorioReportesIaSimulado(retardoSimulado: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: TemaBusveeret.cabinaOscura,
          builder: (context, hijo) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(escalaTexto)),
            child: hijo!,
          ),
          home: PantallaConductorBus(relojActual: () => reloj),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester tester, String texto) async {
    await tester.ensureVisible(find.text(texto));
    await tester.pumpAndSettle();
    await tester.tap(find.text(texto));
    await tester.pumpAndSettle();
  }

  Future<void> reportarTrancon(WidgetTester tester) async {
    await tocar(tester, 'Reportar anomalía en ruta');
    await tocar(tester, 'Trancón fuerte');
  }

  group('Fallas corregidas', () {
    testWidgets('la alerta de una ruta no aparece en la siguiente', (
      tester,
    ) async {
      await montar(tester);
      await tocar(tester, 'Iniciar ruta');
      await reportarTrancon(tester);
      expect(find.textContaining('Alerta activa en ruta'), findsOneWidget);

      await tocar(tester, 'Finalizar ruta');
      await tocar(tester, 'Iniciar ruta');

      expect(find.text('Ruta en curso'), findsOneWidget);
      expect(find.textContaining('Alerta activa en ruta'), findsNothing);
    });

    testWidgets('habilita el inicio sola al llegar la hora', (tester) async {
      reloj = DateTime(2026, 12, 17, 4, 45);
      await montar(tester);
      expect(find.text('Inicio bloqueado por horario'), findsOneWidget);

      reloj = DateTime(2026, 12, 17, 4, 51);
      await tester.pump(const Duration(seconds: 15));

      expect(find.text('Horario autorizado'), findsOneWidget);
      await tocar(tester, 'Iniciar ruta');
      expect(find.text('Ruta en curso'), findsOneWidget);
    });

    testWidgets('el fallo de conexión se quita solo cuando vuelve la señal', (
      tester,
    ) async {
      final repositorio = _RepositorioConCortes();
      await montar(tester, repositorio: repositorio);
      await tocar(tester, 'Iniciar ruta');

      repositorio.sinSenal = true;
      await tester.pump(intervaloActualizacionRuta);
      await tester.pumpAndSettle();
      expect(
        find.text('No pudimos actualizar tu ruta. Sin señal.'),
        findsOneWidget,
      );

      repositorio.sinSenal = false;
      await tester.pump(intervaloActualizacionRuta);
      await tester.pumpAndSettle();
      expect(find.textContaining('No pudimos actualizar'), findsNothing);
    });

    testWidgets('si "Actualizar ruta" falla no dice que no hay cambios', (
      tester,
    ) async {
      final repositorio = _RepositorioConCortes();
      await montar(tester, repositorio: repositorio);
      await tocar(tester, 'Iniciar ruta');

      repositorio.sinSenal = true;
      await tocar(tester, 'Actualizar ruta');

      expect(find.textContaining('No pudimos actualizar'), findsOneWidget);
      expect(find.text('Tu ruta no tiene cambios.'), findsNothing);
    });

    testWidgets('la ruta recuperada se avisa como información, no como error', (
      tester,
    ) async {
      await montar(tester, repositorio: _RepositorioYaIniciado());
      await tocar(tester, 'Iniciar ruta');

      expect(find.byType(AvisoInformativoCabina), findsOneWidget);
      expect(find.byType(AvisoErrorCabina), findsNothing);
    });
  });

  group('Durante y después del recorrido', () {
    testWidgets('muestra el tiempo en ruta y lo actualiza solo', (
      tester,
    ) async {
      await montar(tester);
      await tocar(tester, 'Iniciar ruta');
      expect(find.text('menos de 1 min'), findsOneWidget);

      reloj = DateTime(2026, 12, 17, 10, 25);
      await tester.pump(const Duration(seconds: 15));

      expect(find.text('Tiempo en ruta'), findsOneWidget);
      expect(find.text('25 min'), findsOneWidget);
    });

    testWidgets('al finalizar muestra el resumen y se puede cerrar', (
      tester,
    ) async {
      await montar(tester);
      await tocar(tester, 'Iniciar ruta');
      await tocar(tester, 'Enviar ubicación ahora');
      await reportarTrancon(tester);
      reloj = DateTime(2026, 12, 17, 10, 42);
      await tocar(tester, 'Finalizar ruta');

      expect(find.text('Resumen del recorrido'), findsOneWidget);
      expect(find.text('Terminaste Ruta E21 - Norte Sur.'), findsOneWidget);
      expect(find.text('42 min'), findsOneWidget);
      expect(find.text('2'), findsOneWidget); // ubicaciones
      expect(find.text('1'), findsOneWidget); // anomalías
      expect(find.textContaining('contadas desde que abriste'), findsNothing);

      await tester.tap(find.byTooltip('Cerrar resumen'));
      await tester.pumpAndSettle();
      expect(find.text('Resumen del recorrido'), findsNothing);
    });

    testWidgets('si la ruta se recuperó, el resumen aclara que es parcial', (
      tester,
    ) async {
      final repositorio = RepositorioFlotaBusSimulado(
        retardoSimulado: Duration.zero,
      );
      await repositorio.iniciarViajeConductor(
        rutaId: 'ruta-e21',
        latitudInicial: 3.4850,
        longitudInicial: -76.5120,
        turnosConductor: const [
          TurnoHorario(horaInicio: '05:00', horaFin: '22:00'),
        ],
        ahora: DateTime(2026, 12, 17, 9, 0),
      );
      await montar(tester, repositorio: repositorio);
      await tocar(tester, 'Finalizar ruta');

      expect(find.text('1 h'), findsOneWidget);
      expect(find.textContaining('contadas desde que abriste'), findsOneWidget);
    });

    testWidgets('Finalizar queda separado y los botones son grandes', (
      tester,
    ) async {
      await montar(tester);
      await tocar(tester, 'Iniciar ruta');

      Rect boton(String texto) => tester.getRect(
        find.ancestor(
          of: find.text(texto),
          matching: find.byType(ElevatedButton),
        ),
      );
      final finalizar = boton('Finalizar ruta');
      final anterior = boton('Actualizar ruta');
      expect(
        finalizar.height,
        greaterThanOrEqualTo(BotonOperacionCabina.alturaMinima),
      );
      expect(finalizar.top - anterior.bottom, greaterThanOrEqualTo(40));
    });
  });

  group('Próxima parada', () {
    const trazado = [
      CoordenadaGeo(latitud: 3.50, longitud: -76.50),
      CoordenadaGeo(latitud: 3.40, longitud: -76.50),
    ];
    ParadaBus parada(int orden, double latitud) => ParadaBus(
      id: 'p$orden',
      nombre: 'Parada $orden',
      latitud: latitud,
      longitud: -76.50,
      orden: orden,
    );
    final paradas = [parada(1, 3.50), parada(2, 3.45), parada(3, 3.40)];

    ProgresoParadas en(double latitud, {List<CoordenadaGeo> linea = trazado}) =>
        ProgresoParadas.calcular(
          paradas: paradas,
          trazado: linea,
          posicionBus: CoordenadaGeo(latitud: latitud, longitud: -76.50),
        );

    test('una parada que ya pasó no vuelve a ser la próxima', () {
      // Justo después de la parada 2, que sigue siendo la más cercana.
      final progreso = en(3.445);
      expect(progreso.indiceActual, isNull);
      expect(progreso.indiceProxima, 2);
      expect(progreso.yaPaso(1), isTrue);
      expect(progreso.yaPaso(2), isFalse);
    });

    test('reconoce cuando el bus está en una parada', () {
      final progreso = en(3.45);
      expect(progreso.indiceActual, 1);
      expect(progreso.indiceProxima, 2);
      expect(progreso.yaPaso(0), isTrue);
      expect(progreso.yaPaso(1), isFalse);
    });

    test('en la última parada ya no hay próxima', () {
      final progreso = en(3.40);
      expect(progreso.indiceActual, 2);
      expect(progreso.indiceProxima, isNull);
    });

    test('sin trazado usa la línea entre paradas', () {
      expect(en(3.47, linea: const []).indiceProxima, 1);
    });

    testWidgets('la cabina marca dónde está y cuál sigue', (tester) async {
      await montar(tester);
      await tocar(tester, 'Iniciar ruta');
      expect(find.text('Estás aquí'), findsOneWidget);
      expect(find.text('Próxima parada'), findsOneWidget);

      await tocar(tester, 'Enviar ubicación ahora');
      expect(find.text('Estás aquí'), findsNothing);
      expect(find.text('Ya pasaste'), findsOneWidget);
    });
  });

  group('Tablet y accesibilidad', () {
    for (final (nombre, tamano) in [
      ('tablet horizontal', const Size(1280, 800)),
      ('celular horizontal', const Size(812, 375)),
    ]) {
      testWidgets('en $nombre pone el mapa a un lado y los controles al otro', (
        tester,
      ) async {
        await montar(tester, tamano: tamano);
        await tocar(tester, 'Iniciar ruta');

        final ruta = tester.getRect(find.text('Ruta E21 - Norte Sur'));
        final boton = tester.getRect(
          find.ancestor(
            of: find.text('Finalizar ruta'),
            matching: find.byType(ElevatedButton),
          ),
        );
        expect(boton.left, greaterThan(tamano.width / 2 - 1));
        expect(ruta.left, lessThan(tamano.width / 2));
        expect(tester.takeException(), isNull);
      });
    }

    for (final ancho in [320.0, 360.0]) {
      testWidgets('con letra al doble en ${ancho.toInt()} px no se corta', (
        tester,
      ) async {
        await montar(tester, tamano: Size(ancho, 740), escalaTexto: 2);
        await tocar(tester, 'Iniciar ruta');
        await reportarTrancon(tester);
        reloj = DateTime(2026, 12, 17, 21, 50);
        await tester.pump(const Duration(seconds: 30));
        await tocar(tester, 'Finalizar ruta');

        // Un texto que no cabe hace fallar la prueba con "overflowed".
        expect(find.text('Resumen del recorrido'), findsOneWidget);
      });
    }

    testWidgets('el lector de pantalla entiende la cabina', (tester) async {
      final semantica = tester.ensureSemantics();
      await montar(tester);
      expect(
        tester.getSemantics(find.text('Ruta E21 - Norte Sur')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );

      await tocar(tester, 'Iniciar ruta');
      expect(
        find.bySemanticsLabel('Mapa con la ubicación de tu bus'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'Torre de Cali\s+Próxima parada')),
        findsOneWidget,
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantica.dispose();
    });
  });
}

/// Repositorio que puede quedarse sin señal al consultar las rutas.
class _RepositorioConCortes extends RepositorioFlotaBusSimulado {
  _RepositorioConCortes() : super(retardoSimulado: Duration.zero);

  bool sinSenal = false;

  @override
  Future<List<RutaBus>> listarRutas() async {
    if (sinSenal) {
      throw const ExcepcionApi(mensaje: 'Sin señal.', codigoEstado: 503);
    }
    return super.listarRutas();
  }
}

/// La ruta ya estaba iniciada en otro dispositivo.
class _RepositorioYaIniciado extends RepositorioFlotaBusSimulado {
  _RepositorioYaIniciado() : super(retardoSimulado: Duration.zero);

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
      mensaje: 'Ya tienes una ruta en curso.',
      codigoEstado: 409,
      codigoInterno: codigoViajeYaEnCurso,
    );
  }
}
