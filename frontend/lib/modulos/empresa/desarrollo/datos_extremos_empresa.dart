import '../../flota_bus/datos/repositorio_flota_bus.dart';
import '../../flota_bus/modelos/modelos_flota_bus.dart';

/// Conjuntos de datos para probar el panel contra casos reales difíciles.
///
/// Solo para desarrollo y pruebas: nunca se usa en producción. Los valores
/// respetan los límites del backend (`flota_bus_gtfs/esquemas_http.py`):
/// nombres de 2 a 120 caracteres y cédulas de 4 a 30.
enum EscenarioDatosEmpresa {
  demo('Demo'),
  peorCaso('Peor caso'),
  vacio('Vacío'),
  uno('Uno'),
  muchos('Muchos');

  const EscenarioDatosEmpresa(this.etiqueta);
  final String etiqueta;
}

/// Repositorio simulado que entrega el escenario elegido en la frontera de
/// datos (conductores, rutas y tablero), sin tocar los widgets.
class RepositorioFlotaBusExtremo extends RepositorioFlotaBusSimulado {
  RepositorioFlotaBusExtremo(this.escenario, {DateTime? ahora})
    : _ahora = ahora ?? DateTime.now(),
      super(retardoSimulado: Duration.zero);

  final EscenarioDatosEmpresa escenario;
  final DateTime _ahora;

  @override
  Future<List<ConductorBus>> listarConductores() async => switch (escenario) {
    EscenarioDatosEmpresa.demo => super.listarConductores(),
    EscenarioDatosEmpresa.peorCaso => DatosExtremosEmpresa.conductores,
    EscenarioDatosEmpresa.vacio => const <ConductorBus>[],
    EscenarioDatosEmpresa.uno => [DatosExtremosEmpresa.conductores[1]],
    EscenarioDatosEmpresa.muchos => DatosExtremosEmpresa.muchosConductores(250),
  };

  @override
  Future<List<RutaBus>> listarRutas() async => switch (escenario) {
    EscenarioDatosEmpresa.demo => super.listarRutas(),
    EscenarioDatosEmpresa.peorCaso => DatosExtremosEmpresa.rutas,
    EscenarioDatosEmpresa.vacio => const <RutaBus>[],
    EscenarioDatosEmpresa.uno => [DatosExtremosEmpresa.rutaUnaParada],
    EscenarioDatosEmpresa.muchos => DatosExtremosEmpresa.muchasRutas(40),
  };

  @override
  Future<TableroFlota> obtenerTableroFlota() async {
    if (escenario == EscenarioDatosEmpresa.demo) {
      return super.obtenerTableroFlota();
    }
    final viajes = switch (escenario) {
      EscenarioDatosEmpresa.peorCaso => DatosExtremosEmpresa.viajes(_ahora),
      EscenarioDatosEmpresa.uno => [DatosExtremosEmpresa.viajes(_ahora).first],
      EscenarioDatosEmpresa.muchos => DatosExtremosEmpresa.muchosViajes(
        _ahora,
        40,
      ),
      _ => const <ViajeBusActivo>[],
    };
    final conductores = await listarConductores();
    return TableroFlota(
      empresaId: 'emp-001',
      totalConductores: conductores.length,
      conductoresHabilitados: conductores.where((c) => c.activo).length,
      conductoresEnRuta: viajes.length,
      viajesActivos: viajes,
    );
  }
}

abstract final class DatosExtremosEmpresa {
  /// 120 caracteres: el máximo que acepta el backend para el nombre.
  static const nombreRutaLargo =
      'Ruta A12 - Terminal de Transportes de Cali por la Avenida Tercera '
      'Norte, Calle Quinta y Pasoancho hasta Univalle Meléndez';

  static const motivoLargo =
      'Cierre total de la Calle Quinta entre Carreras 34 y 56 por el Desfile '
      'de Autos Clásicos y Antiguos de la Feria de Cali, hasta las 11 p. m.';

  static const _lineaNorteSur = [
    CoordenadaGeo(latitud: 3.4850, longitud: -76.5120),
    CoordenadaGeo(latitud: 3.4516, longitud: -76.5320),
    CoordenadaGeo(latitud: 3.4180, longitud: -76.5360),
    CoordenadaGeo(latitud: 3.3750, longitud: -76.5330),
  ];

  static const _lineaCorta = [
    CoordenadaGeo(latitud: 3.4400, longitud: -76.5200),
    CoordenadaGeo(latitud: 3.4405, longitud: -76.5195),
  ];

  static final List<ConductorBus> conductores = [
    const ConductorBus(
      id: 'cx-1',
      empresaId: 'emp-001',
      cedula: '1144205783',
      nombre: 'María de los Ángeles Castañeda Villarreal de Benavides',
      horariosTurno: [
        TurnoHorario(horaInicio: '04:30', horaFin: '07:00', diaSemana: 0),
        TurnoHorario(horaInicio: '07:30', horaFin: '11:45', diaSemana: 0),
        TurnoHorario(horaInicio: '12:30', horaFin: '15:00', diaSemana: 2),
        TurnoHorario(horaInicio: '15:15', horaFin: '18:40', diaSemana: 4),
        TurnoHorario(horaInicio: '19:00', horaFin: '21:30', diaSemana: 5),
        TurnoHorario(horaInicio: '22:00', horaFin: '04:00', diaSemana: 6),
      ],
      rutaHabitualId: 'rx-larga',
    ),
    const ConductorBus(
      id: 'cx-2',
      empresaId: 'emp-001',
      cedula: '4321',
      nombre: 'Jo',
      horariosTurno: [],
    ),
    const ConductorBus(
      id: 'cx-3',
      empresaId: 'emp-001',
      cedula: '1006543210987654321',
      nombre: 'Juan Sebastián Ñañez Ocampo III',
      horariosTurno: [TurnoHorario(horaInicio: '22:00', horaFin: '06:00')],
      rutaHabitualId: 'rx-borrada',
      activo: false,
    ),
    const ConductorBus(
      id: 'cx-4',
      empresaId: 'emp-001',
      cedula: '94512077',
      nombre: 'Óscar Iván Muñoz-Grisales',
      horariosTurno: [TurnoHorario(horaInicio: '05:00', horaFin: '13:00')],
      rutaHabitualId: 'rx-gratis',
    ),
  ];

  static final RutaBus rutaLarga = RutaBus(
    id: 'rx-larga',
    empresaId: 'emp-001',
    nombre: nombreRutaLargo,
    origen: 'Terminal de Transportes de Cali – Plataforma 3, salida sur',
    destino: 'Universidad del Valle, sede Meléndez, portería de la Calle 13',
    tarifaCop: 12500,
    geometria: _lineaNorteSur,
    geometriaVigente: [
      for (final p in _lineaNorteSur)
        CoordenadaGeo(latitud: p.latitud + 0.004, longitud: p.longitud - 0.006),
    ],
    duracionEstimadaMin: 135,
    usaParadas: true,
    paradas: [
      for (var i = 0; i < 25; i++)
        ParadaBus(
          id: 'px-$i',
          nombre: i == 3
              ? 'Estación Intermedia Centro Comercial Chipichape, costado de la Avenida Sexta Norte'
              : 'Parada ${i + 1}',
          latitud: 3.485 - i * 0.0044,
          longitud: -76.512 - (i.isEven ? 0.008 : 0.016),
          orden: i + 1,
        ),
    ],
    desvioActivo: const DesvioRuta(
      motivo: motivoLargo,
      geometria: _lineaNorteSur,
      activo: true,
    ),
  );

  static const RutaBus rutaGratis = RutaBus(
    id: 'rx-gratis',
    empresaId: 'emp-001',
    nombre: 'Alimentador Calipso',
    origen: 'Calipso',
    destino: 'Andrés Sanín',
    tarifaCop: 0,
    geometria: _lineaCorta,
    geometriaVigente: _lineaCorta,
    duracionEstimadaMin: 1,
    usaParadas: false,
  );

  static const RutaBus rutaUnaParada = RutaBus(
    id: 'rx-una',
    empresaId: 'emp-001',
    nombre: 'Ruta T1 - Expreso',
    origen: 'Menga',
    destino: 'Centro',
    tarifaCop: 3200,
    geometria: _lineaNorteSur,
    geometriaVigente: _lineaNorteSur,
    duracionEstimadaMin: 60,
    usaParadas: true,
    paradas: [
      ParadaBus(nombre: 'Única', latitud: 3.4516, longitud: -76.532, orden: 1),
    ],
  );

  static final List<RutaBus> rutas = [rutaLarga, rutaGratis, rutaUnaParada];

  static List<ViajeBusActivo> viajes(DateTime ahora) => [
    // Bus del conductor de nombre largo, en el desvío, turno por vencer.
    ViajeBusActivo(
      id: 'vx-1',
      rutaId: 'rx-larga',
      empresaId: 'emp-001',
      conductorId: 'cx-1',
      latitud: 3.4556,
      longitud: -76.538,
      velocidadKmh: 112.4,
      rumboGrados: 182,
      estado: 'en_curso',
      iniciadoEn: ahora.subtract(const Duration(hours: 11, minutes: 52)),
      finTurnoEn: ahora.add(const Duration(minutes: 4)),
      ultimaActualizacion: ahora,
    ),
    // Conductor que ya no existe, ruta borrada, sin señal hace rato.
    ViajeBusActivo(
      id: 'vx-2',
      rutaId: 'rx-borrada',
      empresaId: 'emp-001',
      conductorId: 'cb-999',
      latitud: 3.4562,
      longitud: -76.5372,
      velocidadKmh: 0,
      rumboGrados: 0,
      estado: 'en_curso',
      iniciadoEn: ahora.subtract(const Duration(days: 1, hours: 2)),
      finTurnoEn: ahora.subtract(const Duration(hours: 3)),
      ultimaActualizacion: ahora.subtract(const Duration(hours: 2, minutes: 7)),
    ),
    // Detenido en un trancón, casi en el mismo punto que el anterior.
    ViajeBusActivo(
      id: 'vx-3',
      rutaId: 'rx-gratis',
      empresaId: 'emp-001',
      conductorId: 'cx-4',
      latitud: 3.4550,
      longitud: -76.5385,
      velocidadKmh: 0,
      rumboGrados: 359,
      estado: 'en_curso',
      iniciadoEn: ahora,
      finTurnoEn: ahora.add(const Duration(hours: 8)),
      ultimaActualizacion: ahora.subtract(const Duration(seconds: 59)),
    ),
  ];

  static List<ConductorBus> muchosConductores(int cantidad) => [
    for (var i = 0; i < cantidad; i++)
      ConductorBus(
        id: 'cm-$i',
        empresaId: 'emp-001',
        cedula: '${1000000000 + i * 7919}',
        nombre: _nombres[i % _nombres.length],
        horariosTurno: const [
          TurnoHorario(horaInicio: '06:00', horaFin: '14:00'),
        ],
        rutaHabitualId: i % 5 == 0 ? null : 'rm-${i % 40}',
        activo: i % 9 != 0,
      ),
  ];

  static List<RutaBus> muchasRutas(int cantidad) => [
    for (var i = 0; i < cantidad; i++)
      RutaBus(
        id: 'rm-$i',
        empresaId: 'emp-001',
        nombre: 'Ruta M${i + 1} - Circular ${i.isEven ? 'Norte' : 'Sur'}',
        origen: 'Terminal',
        destino: 'Barrio ${i + 1}',
        tarifaCop: 2900,
        geometria: [
          for (final p in _lineaNorteSur)
            CoordenadaGeo(
              latitud: p.latitud,
              longitud: p.longitud + (i - 20) * 0.003,
            ),
        ],
        geometriaVigente: [
          for (final p in _lineaNorteSur)
            CoordenadaGeo(
              latitud: p.latitud,
              longitud: p.longitud + (i - 20) * 0.003,
            ),
        ],
        duracionEstimadaMin: 45,
        usaParadas: false,
      ),
  ];

  static List<ViajeBusActivo> muchosViajes(DateTime ahora, int cantidad) => [
    for (var i = 0; i < cantidad; i++)
      ViajeBusActivo(
        id: 'vm-$i',
        rutaId: 'rm-$i',
        empresaId: 'emp-001',
        conductorId: 'cm-${i + 1}',
        latitud: 3.45 - (i % 7) * 0.004,
        longitud: -76.532 + (i - 20) * 0.003,
        velocidadKmh: 20.0 + i,
        rumboGrados: (i * 37) % 360,
        estado: 'en_curso',
        iniciadoEn: ahora.subtract(Duration(minutes: 5 + i)),
        finTurnoEn: ahora.add(Duration(hours: 1 + i % 4)),
        ultimaActualizacion: ahora,
      ),
  ];

  static const _nombres = [
    'Carlos Andrés Ramírez',
    'Luz Dary Ocampo',
    'Jhon Fredy Mosquera Rentería',
    'Ana María de la Cruz Velasco',
    'Wílmer Ospina',
    'Yuliana Andrea Cárdenas Bermúdez',
    'Édgar',
  ];
}
