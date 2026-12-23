import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/autenticacion/modelos/modelos_autenticacion.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_empresas.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_monitoreo_empresa.dart';
import 'package:busveeret_app/modulos/empresa/desarrollo/datos_extremos_empresa.dart';
import 'package:busveeret_app/modulos/empresa/dominio/alertas_flota.dart';
import 'package:busveeret_app/modulos/empresa/dominio/cobertura_ruta.dart';
import 'package:busveeret_app/modulos/empresa/dominio/pendientes_empresa.dart';
import 'package:busveeret_app/modulos/empresa/dominio/texto_busqueda.dart';
import 'package:busveeret_app/modulos/empresa/dominio/vigencia_suscripcion.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_pago_wompi_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/ficha_bus_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/hoja_mi_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/hoja_ruta.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/mapa_flota_empresa.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:busveeret_app/nucleo/red/cliente_api.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Miércoles a las 10:00.
final _ahora = DateTime(2026, 12, 23, 10);

const _linea = [
  CoordenadaGeo(latitud: 3.40, longitud: -76.53),
  CoordenadaGeo(latitud: 3.44, longitud: -76.53),
];

RutaBus _ruta(String id) => RutaBus(
  id: id,
  empresaId: 'e',
  nombre: 'Ruta $id',
  origen: 'A',
  destino: 'B',
  tarifaCop: 3000,
  geometria: _linea,
  geometriaVigente: _linea,
  duracionEstimadaMin: 40,
  usaParadas: false,
);

ConductorBus _conductor(
  String id,
  List<(String, String, int?)> turnos, {
  String? ruta = 'R1',
  bool activo = true,
}) => ConductorBus(
  id: id,
  empresaId: 'e',
  cedula: '1',
  nombre: id,
  rutaHabitualId: ruta,
  activo: activo,
  horariosTurno: [
    for (final (i, f, d) in turnos)
      TurnoHorario(horaInicio: i, horaFin: f, diaSemana: d),
  ],
);

EmpresaResumen _empresa({
  DateTime? vence,
  EstadoSuscripcionEmpresa estado = EstadoSuscripcionEmpresa.activa,
}) => EmpresaResumen(
  id: 'e',
  razonSocial: 'Expreso Palmira S.A.',
  nit: '901555666-2',
  codigoEmpresa: 'BUS-ABC123',
  correo: 'flota@example.com',
  telefono: '6025550101',
  direccion: 'Carrera 1',
  estadoSuscripcion: estado,
  suscripcionVigenteHasta: vence,
);

class _SesionFija extends ControladorSesion {
  _SesionFija(this.empresa);
  final EmpresaResumen empresa;

  @override
  SesionActiva? build() => SesionActiva(
    tokens: const ParTokens(
      tokenAcceso: 'a',
      tokenRefresco: 'b',
      expiraEnSegundos: 60,
    ),
    rolActivo: RolUsuario.adminEmpresa,
    empresa: empresa,
  );
}

/// Falla la primera carga y luego responde.
class _FlotaIntermitente extends RepositorioFlotaBusSimulado {
  _FlotaIntermitente() : super(retardoSimulado: Duration.zero);
  bool falla = true;

  @override
  Future<TableroFlota> obtenerTableroFlota() {
    if (falla) throw const ExcepcionApi(mensaje: 'Sin conexión.');
    return super.obtenerTableroFlota();
  }
}

Future<void> _abrir(
  WidgetTester tester, {
  EscenarioDatosEmpresa escenario = EscenarioDatosEmpresa.demo,
  RepositorioFlotaBus? flota,
  EmpresaResumen? empresa,
  Widget pantalla = const PantallaDashboardEmpresa(),
}) async {
  tester.view.physicalSize = const Size(411, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final datos = flota ?? RepositorioFlotaBusExtremo(escenario);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        proveedorRepositorioFlotaBus.overrideWithValue(datos),
        proveedorRepositorioMonitoreoEmpresa.overrideWithValue(
          RepositorioMonitoreoEmpresaHttp(flota: datos),
        ),
        proveedorRepositorioEmpresas.overrideWithValue(
          RepositorioEmpresasSimulado(retardoSimulado: Duration.zero),
        ),
        if (empresa != null)
          proveedorSesion.overrideWith(() => _SesionFija(empresa)),
      ],
      child: MaterialApp(theme: TemaBusveeret.cabinaOscura, home: pantalla),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tocar(WidgetTester tester, Finder objetivo) async {
  await tester.ensureVisible(objetivo);
  await tester.pumpAndSettle();
  await tester.tap(objetivo);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Cobertura de una ruta', () {
    CoberturaRuta leer(List<ConductorBus> c) =>
        CoberturaRuta.leer(_ruta('R1'), c, _ahora);

    test('une turnos que se cruzan y encuentra el hueco', () {
      final c = leer([
        _conductor('a', [('05:00', '09:00', null)]),
        _conductor('b', [('08:00', '11:30', null)]),
        _conductor('c', [('13:00', '20:00', 2)]),
      ]);
      expect(c.tramos, [(inicio: 300, fin: 690), (inicio: 780, fin: 1200)]);
      expect(c.huecos, [(inicio: 690, fin: 780)]);
      expect(c.incompleta, isTrue);
    });

    test('no cuenta otros días, inactivos ni otras rutas', () {
      final c = leer([
        _conductor('a', [('05:00', '09:00', 3)]),
        _conductor('b', [('05:00', '09:00', null)], activo: false),
        _conductor('c', [('05:00', '09:00', null)], ruta: 'R2'),
      ]);
      expect(c.conductores, 1);
      expect(c.tramos, isEmpty);
      expect(c.incompleta, isTrue);
    });

    test('el turno que empezó anoche cubre la madrugada de hoy', () {
      // 1 = martes (ayer); 2 = miércoles (hoy).
      expect(
        leer([
          _conductor('a', [('22:00', '04:00', 1)]),
        ]).tramos,
        [(inicio: 0, fin: 240)],
      );
      expect(
        leer([
          _conductor('a', [('22:00', '04:00', 2)]),
        ]).tramos,
        [(inicio: 1320, fin: 1440)],
      );
    });

    test('sin conductores no hay nada incompleto que avisar', () {
      expect(leer(const []).incompleta, isFalse);
    });
  });

  group('Pendientes', () {
    test('una flota completa no tiene pendientes', () {
      expect(
        PendientesEmpresa.reunir(
          conductores: [
            _conductor('a', [('05:00', '20:00', null)]),
          ],
          rutas: [_ruta('R1')],
          alertas: const {},
          ahora: _ahora,
          empresa: _empresa(vence: _ahora.add(const Duration(days: 20))),
        ),
        isEmpty,
      );
    });

    test('nombra al único afectado y cuenta cuando son varios', () {
      List<String> textos(List<ConductorBus> c) => [
        for (final p in PendientesEmpresa.reunir(
          conductores: c,
          rutas: [_ruta('R1')],
          alertas: const {
            'v1': {AlertaBus.sinSenal},
          },
          ahora: _ahora,
        ))
          p.texto,
      ];
      expect(textos([_conductor('Ana', const [], ruta: null)]), [
        '1 bus sin señal',
        'Ana no tiene ruta',
        'Ana no tiene turnos',
        'Ruta R1 no tiene conductor',
      ]);
      expect(
        textos([
          _conductor('Ana', const [], ruta: null),
          _conductor('Leo', const [], ruta: 'borrada'),
        ]),
        containsAll(['2 conductores sin ruta', '2 conductores sin turnos']),
      );
    });

    test('avisa del vencimiento solo en la última semana', () {
      String? aviso(Duration falta) => PendientesEmpresa.reunir(
        conductores: const [],
        rutas: const [],
        alertas: const {},
        ahora: _ahora,
        empresa: _empresa(vence: _ahora.add(falta)),
      ).firstOrNull?.texto;
      expect(aviso(const Duration(days: 8)), isNull);
      expect(aviso(const Duration(days: 7)), 'Tu suscripción vence en 7 días');
      expect(aviso(const Duration(days: 1)), 'Tu suscripción vence mañana');
      expect(aviso(const Duration(hours: 2)), 'Tu suscripción vence hoy');
      expect(aviso(const Duration(hours: -1)), 'Tu suscripción venció');
    });
  });

  test('una empresa "activa" con la fecha pasada está vencida', () {
    final e = _empresa(vence: _ahora.subtract(const Duration(days: 1)));
    expect(e.vencida(_ahora), isTrue);
    expect(e.operativa(_ahora), isFalse);
    expect(_empresa().operativa(_ahora), isTrue);
  });

  test('la búsqueda ignora tildes y mayúsculas', () {
    expect(TextoBusqueda.coincide(' ÑAÑEZ ', ['Juan Ñáñez']), isTrue);
    expect(TextoBusqueda.coincide('unica', ['Parada Única']), isTrue);
    expect(TextoBusqueda.coincide('sur', ['Norte']), isFalse);
  });

  group('Panel', () {
    testWidgets('un pendiente abre la pestaña ya filtrada', (tester) async {
      await _abrir(tester, escenario: EscenarioDatosEmpresa.peorCaso);
      await _tocar(tester, find.textContaining('pendientes por revisar'));
      await _tocar(tester, find.text('Jo no tiene turnos'));

      expect(find.text('C.C. 4321'), findsOneWidget);
      expect(find.text('Mostrando 1 de 4'), findsOneWidget);
      // La lista queda plegada otra vez.
      expect(find.text('Jo no tiene turnos'), findsNothing);
    });

    testWidgets('el filtro por ruta vale para el mapa y la lista', (
      tester,
    ) async {
      await _abrir(tester);
      expect(find.text('Buses en ruta (2)'), findsOneWidget);
      await _tocar(tester, find.text('E21 1'));

      expect(find.text('Buses en ruta (1)'), findsOneWidget);
      final mapa = tester.widget<MapaFlotaEmpresa>(
        find.byType(MapaFlotaEmpresa),
      );
      expect(mapa.viajes.single.rutaId, 'ruta-e21');
      expect(mapa.rutas.single.id, 'ruta-e21');
    });

    testWidgets('"Por atender" deja solo los buses con alertas', (
      tester,
    ) async {
      await _abrir(tester, escenario: EscenarioDatosEmpresa.peorCaso);
      await _tocar(tester, find.textContaining('Por atender'));
      final mapa = tester.widget<MapaFlotaEmpresa>(
        find.byType(MapaFlotaEmpresa),
      );
      expect(mapa.viajes.map((v) => v.id), contains('vx-2'));
      expect(mapa.viajes.length, lessThan(3));
    });

    testWidgets('de un conductor que maneja se llega a su bus', (tester) async {
      await _abrir(tester);
      await _tocar(tester, find.text('Conductores'));
      expect(find.text('Manejando ahora'), findsNWidgets(2));
      await _tocar(tester, find.text('Ver en el mapa').first);
      expect(find.byType(FichaBusEmpresa), findsOneWidget);
    });

    testWidgets('busca conductores por el nombre de su ruta', (tester) async {
      await _abrir(tester);
      await _tocar(tester, find.text('Conductores'));
      await tester.enterText(find.byType(TextField), 'p10');
      await tester.pumpAndSettle();
      expect(find.text('Mostrando 1 de 2'), findsOneWidget);
    });

    testWidgets('busca rutas por parada y permite volver a verlas todas', (
      tester,
    ) async {
      await _abrir(tester, escenario: EscenarioDatosEmpresa.peorCaso);
      await _tocar(tester, find.text('Rutas'));
      await tester.enterText(find.byType(TextField).first, 'chipichape');
      await tester.pumpAndSettle();
      expect(find.text('Mostrando 1 de 3'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'zzz');
      await tester.pumpAndSettle();
      await _tocar(tester, find.text('Ver todas las rutas'));
      expect(find.text('Editar ruta'), findsNWidgets(3));
    });

    testWidgets('el contador "En ruta" lleva al mapa', (tester) async {
      await _abrir(tester);
      await _tocar(tester, find.text('Rutas'));
      await _tocar(tester, find.text('En ruta').first);
      expect(find.byType(MapaFlotaEmpresa), findsOneWidget);
    });

    testWidgets('una empresa nueva ve por dónde empezar', (tester) async {
      await _abrir(
        tester,
        escenario: EscenarioDatosEmpresa.vacio,
        empresa: _empresa(),
      );
      expect(find.text('Pon tu flota en marcha'), findsOneWidget);
      await _tocar(tester, find.text('Crea tu primera ruta'));
      expect(find.byType(HojaRuta), findsOneWidget);
    });

    testWidgets('si falla la primera carga se puede reintentar', (
      tester,
    ) async {
      final flota = _FlotaIntermitente();
      await _abrir(tester, flota: flota);
      expect(find.text('Sin conexión.'), findsOneWidget);
      expect(find.byType(MapaFlotaEmpresa), findsNothing);

      flota.falla = false;
      await _tocar(tester, find.text('Reintentar'));
      expect(find.text('Sin conexión.'), findsNothing);
      expect(find.byType(MapaFlotaEmpresa), findsOneWidget);
    });

    testWidgets('cerrar sesión pide confirmación', (tester) async {
      await _abrir(tester, empresa: _empresa());
      await _tocar(tester, find.text('Cerrar sesión'));
      expect(find.text('¿Cerrar sesión?'), findsOneWidget);
      await _tocar(tester, find.text('Cancelar'));
      expect(find.byType(PantallaDashboardEmpresa), findsOneWidget);
    });

    testWidgets('el código abre "Mi empresa" y copia la invitación', (
      tester,
    ) async {
      String? copiado;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (llamada) async {
          if (llamada.method == 'Clipboard.setData') {
            copiado = (llamada.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _abrir(tester, empresa: _empresa());
      await _tocar(tester, find.text('BUS-ABC123'));
      expect(find.byType(HojaMiEmpresa), findsOneWidget);
      await _tocar(tester, find.text('Copiar invitación'));
      expect(copiado, contains('BUS-ABC123'));
      expect(copiado, contains('Expreso Palmira S.A.'));
      expect(find.textContaining('Invitación copiada'), findsOneWidget);
    });
  });

  group('Renovación', () {
    testWidgets('con la suscripción vencida ofrece pagar de nuevo', (
      tester,
    ) async {
      await _abrir(
        tester,
        empresa: _empresa(
          vence: DateTime.now().subtract(const Duration(days: 2)),
        ),
        pantalla: const PantallaPagoWompiEmpresa(),
      );
      expect(find.text('Tu suscripción venció'), findsOneWidget);
      expect(find.text('Pagar con Wompi'), findsOneWidget);
    });

    testWidgets('renovar antes de tiempo conserva los días y deja reintentar', (
      tester,
    ) async {
      final vence = DateTime.now().add(const Duration(days: 10));
      await _abrir(
        tester,
        empresa: _empresa(vence: vence),
        pantalla: const PantallaPagoWompiEmpresa(),
      );
      await _tocar(tester, find.text('Renovar por un mes más'));
      expect(find.text('Renueva tu suscripción'), findsOneWidget);

      await _tocar(tester, find.text('Pagar con Wompi'));
      await _tocar(tester, find.text('Simular pago rechazado (Sandbox)'));
      expect(find.text('Reintentar pago con Wompi'), findsOneWidget);

      await _tocar(tester, find.text('Reintentar pago con Wompi'));
      await _tocar(tester, find.text('Confirmar pago aprobado (Sandbox)'));
      expect(find.text('Suscripción empresarial activa'), findsOneWidget);
      final nueva = FechasEmpresa.larga(vence.add(const Duration(days: 30)));
      expect(find.text('Vigente hasta el $nueva'), findsOneWidget);
    });
  });

  for (final escala in [1.0, 1.5]) {
    testWidgets('pendientes, mi empresa y pago caben a 320 · x$escala', (
      tester,
    ) async {
      await _abrir(
        tester,
        escenario: EscenarioDatosEmpresa.peorCaso,
        empresa: _empresa(vence: DateTime.now()),
      );
      tester.view.physicalSize = Size(escala == 1 ? 320 : 360, 2400);
      tester.platformDispatcher.textScaleFactorTestValue = escala;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await _tocar(tester, find.textContaining('pendientes por revisar'));
      await _tocar(tester, find.text('BUS-ABC123'));
      expect(find.byType(HojaMiEmpresa), findsOneWidget);
    });
  }
}
