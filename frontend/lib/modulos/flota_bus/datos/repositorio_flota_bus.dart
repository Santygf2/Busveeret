import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../nucleo/proveedores_nucleo.dart';
import '../../../nucleo/red/cliente_api.dart';
import '../modelos/modelos_flota_bus.dart';

/// Puerto de datos para todo el Módulo 02 (`flota_bus_gtfs`, puerto 8002).
abstract class RepositorioFlotaBus {
  // === Dashboard Empresa ===
  Future<TableroFlota> obtenerTableroFlota();
  Future<List<ConductorBus>> listarConductores();
  Future<ConductorBus> crearConductor({
    required String cedula,
    required String nombre,
    required List<TurnoHorario> horariosTurno,
    String? rutaHabitualId,
  });
  Future<ConductorBus> desactivarConductor(String conductorId);

  Future<List<RutaBus>> listarRutas();
  Future<RutaBus> crearRuta({
    required String nombre,
    required String origen,
    required String destino,
    required int tarifaCop,
    required int duracionEstimadaMin,
    required bool usaParadas,
    required List<CoordenadaGeo> geometria,
    List<ParadaBus> paradas = const [],
  });
  Future<RutaBus> configurarDesvio({
    required String rutaId,
    required bool activo,
    required String motivo,
    List<CoordenadaGeo>? geometriaAlterna,
    List<ParadaBus> paradasAlternas = const [],
  });

  // === Operación Conductor de Bus ===
  Future<ViajeBusActivo?> obtenerViajeActivoConductor();
  Future<List<TurnoHorario>> obtenerTurnosConductorActual(String cedula);
  Future<ViajeBusActivo> iniciarViajeConductor({
    required String rutaId,
    required double latitudInicial,
    required double longitudInicial,
    required List<TurnoHorario> turnosConductor,
    DateTime? ahora,
  });
  Future<ViajeBusActivo> enviarTelemetriaConductor({
    required double latitud,
    required double longitud,
    required double velocidadKmh,
    required double rumboGrados,
  });
  Future<ViajeBusActivo> finalizarViajeConductor();

  // === Pasajero Bus ===
  Future<List<FichaBusEnVivo>> buscarBusesPorDestino({
    required double latPasajero,
    required double lonPasajero,
    required double latDestino,
    required double lonDestino,
    String? textoDestino,
  });
}

/// Adaptador HTTP conectado al microservicio `flota_bus_gtfs` (puerto 8002).
class RepositorioFlotaBusHttp implements RepositorioFlotaBus {
  RepositorioFlotaBusHttp({required this.clienteApi});

  final ClienteApi clienteApi;

  @override
  Future<TableroFlota> obtenerTableroFlota() async {
    final respuesta = await clienteApi.obtener('/flota/tablero');
    return TableroFlota.desdeJson(respuesta);
  }

  @override
  Future<List<ConductorBus>> listarConductores() async {
    final respuesta = await clienteApi.obtener('/flota/conductores');
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(ConductorBus.desdeJson)
        .toList();
  }

  @override
  Future<ConductorBus> crearConductor({
    required String cedula,
    required String nombre,
    required List<TurnoHorario> horariosTurno,
    String? rutaHabitualId,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/flota/conductores',
      cuerpo: {
        'cedula': cedula.trim(),
        'nombre': nombre.trim(),
        'horarios_turno': horariosTurno.map((t) => t.aJson()).toList(),
        'ruta_habitual_id': ?rutaHabitualId,
      },
    );
    return ConductorBus.desdeJson(respuesta);
  }

  @override
  Future<ConductorBus> desactivarConductor(String conductorId) async {
    final respuesta = await clienteApi.enviarDelete(
      '/flota/conductores/$conductorId',
    );
    return ConductorBus.desdeJson(respuesta);
  }

  @override
  Future<List<RutaBus>> listarRutas() async {
    final respuesta = await clienteApi.obtener('/flota/rutas');
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(RutaBus.desdeJson)
        .toList();
  }

  @override
  Future<RutaBus> crearRuta({
    required String nombre,
    required String origen,
    required String destino,
    required int tarifaCop,
    required int duracionEstimadaMin,
    required bool usaParadas,
    required List<CoordenadaGeo> geometria,
    List<ParadaBus> paradas = const [],
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/flota/rutas',
      cuerpo: {
        'nombre': nombre.trim(),
        'origen': origen.trim(),
        'destino': destino.trim(),
        'tarifa_cop': tarifaCop,
        'duracion_estimada_min': duracionEstimadaMin,
        'usa_paradas': usaParadas,
        'geometria': CoordenadaGeo.listaAGeoJsonLineString(geometria),
        'paradas': paradas.map((p) => p.aJson()).toList(),
      },
    );
    return RutaBus.desdeJson(respuesta);
  }

  @override
  Future<RutaBus> configurarDesvio({
    required String rutaId,
    required bool activo,
    required String motivo,
    List<CoordenadaGeo>? geometriaAlterna,
    List<ParadaBus> paradasAlternas = const [],
  }) async {
    final respuesta = await clienteApi.enviarPut(
      '/flota/rutas/$rutaId/desvio',
      cuerpo: {
        'activo': activo,
        'motivo': motivo.trim(),
        if (geometriaAlterna != null)
          'geometria': CoordenadaGeo.listaAGeoJsonLineString(geometriaAlterna),
        if (paradasAlternas.isNotEmpty)
          'paradas_alternas': [for (final p in paradasAlternas) p.aJson()],
      },
    );
    return RutaBus.desdeJson(respuesta);
  }

  @override
  Future<ViajeBusActivo?> obtenerViajeActivoConductor() async {
    final respuesta = await clienteApi.obtener('/conductor-bus/viaje/activo');
    if (respuesta.isEmpty || respuesta['id'] == null) return null;
    return ViajeBusActivo.desdeJson(respuesta);
  }

  @override
  Future<List<TurnoHorario>> obtenerTurnosConductorActual(String cedula) async {
    return const [TurnoHorario(horaInicio: '05:00', horaFin: '22:00')];
  }

  @override
  Future<ViajeBusActivo> iniciarViajeConductor({
    required String rutaId,
    required double latitudInicial,
    required double longitudInicial,
    required List<TurnoHorario> turnosConductor,
    DateTime? ahora,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/conductor-bus/viaje/iniciar',
      cuerpo: {
        'ruta_id': rutaId,
        'latitud_inicial': latitudInicial,
        'longitud_inicial': longitudInicial,
      },
    );
    return ViajeBusActivo.desdeJson(respuesta);
  }

  @override
  Future<ViajeBusActivo> enviarTelemetriaConductor({
    required double latitud,
    required double longitud,
    required double velocidadKmh,
    required double rumboGrados,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/conductor-bus/viaje/telemetria',
      cuerpo: {
        'latitud': latitud,
        'longitud': longitud,
        'velocidad_kmh': velocidadKmh,
        'rumbo_grados': rumboGrados,
      },
    );
    return ViajeBusActivo.desdeJson(respuesta);
  }

  @override
  Future<ViajeBusActivo> finalizarViajeConductor() async {
    final respuesta = await clienteApi.enviarPost('/conductor-bus/viaje/finalizar');
    return ViajeBusActivo.desdeJson(respuesta);
  }

  @override
  Future<List<FichaBusEnVivo>> buscarBusesPorDestino({
    required double latPasajero,
    required double lonPasajero,
    required double latDestino,
    required double lonDestino,
    String? textoDestino,
  }) async {
    final destinoQuery = textoDestino != null && textoDestino.trim().isNotEmpty
        ? '&texto_destino=${Uri.encodeQueryComponent(textoDestino.trim())}'
        : '';
    final respuesta = await clienteApi.obtener(
      '/pasajero/buses/buscar?lat_pasajero=$latPasajero&lon_pasajero=$lonPasajero&lat_destino=$latDestino&lon_destino=$lonDestino$destinoQuery',
      incluirAutorizacion: false,
    );
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(FichaBusEnVivo.desdeJson)
        .toList();
  }
}

/// Adaptador simulado en memoria con rutas reales de Cali, paradas opcionales,
/// telemetría GPS y validación estricta de turno (10 min / fin de turno).
class RepositorioFlotaBusSimulado implements RepositorioFlotaBus {
  RepositorioFlotaBusSimulado({
    this.retardoSimulado = const Duration(milliseconds: 160),
  }) {
    _sembrarDatos();
  }

  final Duration retardoSimulado;
  final List<ConductorBus> _conductores = [];
  final List<RutaBus> _rutas = [];
  final List<ViajeBusActivo> _viajesActivos = [];
  ViajeBusActivo? _viajeConductorActual;
  int _secuencia = 200;

  void _sembrarDatos() {
    const geomE21 = [
      CoordenadaGeo(latitud: 3.4850, longitud: -76.5120),
      CoordenadaGeo(latitud: 3.4516, longitud: -76.5320),
      CoordenadaGeo(latitud: 3.4180, longitud: -76.5360),
      CoordenadaGeo(latitud: 3.3750, longitud: -76.5330),
    ];
    const geomP10 = [
      CoordenadaGeo(latitud: 3.4620, longitud: -76.5250),
      CoordenadaGeo(latitud: 3.4480, longitud: -76.5310),
      CoordenadaGeo(latitud: 3.4310, longitud: -76.5440),
      CoordenadaGeo(latitud: 3.4020, longitud: -76.5480),
    ];

    _rutas.addAll(const [
      RutaBus(
        id: 'ruta-e21',
        empresaId: 'emp-001',
        nombre: 'Ruta E21 - Norte Sur',
        origen: 'Terminal Menga',
        destino: 'Universidades',
        tarifaCop: 2900,
        geometria: geomE21,
        geometriaVigente: geomE21,
        duracionEstimadaMin: 45,
        usaParadas: true,
        paradas: [
          ParadaBus(
            id: 'par-1',
            nombre: 'Estación Menga',
            latitud: 3.4850,
            longitud: -76.5120,
            orden: 1,
            referencia: 'Entrada principal norte',
          ),
          ParadaBus(
            id: 'par-2',
            nombre: 'Torre de Cali',
            latitud: 3.4516,
            longitud: -76.5320,
            orden: 2,
            referencia: 'Avenida de las Américas',
          ),
          ParadaBus(
            id: 'par-3',
            nombre: 'Estación Universidades',
            latitud: 3.3750,
            longitud: -76.5330,
            orden: 3,
            referencia: 'Calle 16 con Carrera 100',
          ),
        ],
        conductoresAsignados: ['cb-001'],
      ),
      RutaBus(
        id: 'ruta-p10',
        empresaId: 'emp-001',
        nombre: 'Ruta P10 - Centro Sur',
        origen: 'Centro Histórico',
        destino: 'Meléndez',
        tarifaCop: 2900,
        geometria: geomP10,
        geometriaVigente: geomP10,
        duracionEstimadaMin: 35,
        usaParadas: false,
        paradas: [],
        conductoresAsignados: ['cb-003'],
      ),
    ]);

    _conductores.addAll(const [
      ConductorBus(
        id: 'cb-001',
        empresaId: 'emp-001',
        cedula: '1020304050',
        nombre: 'Jairo Ramírez',
        horariosTurno: [TurnoHorario(horaInicio: '05:00', horaFin: '22:00')],
        rutaHabitualId: 'ruta-e21',
      ),
      ConductorBus(
        id: 'cb-003',
        empresaId: 'emp-001',
        cedula: '1040506070',
        nombre: 'Óscar Valencia',
        horariosTurno: [TurnoHorario(horaInicio: '06:00', horaFin: '14:00')],
        rutaHabitualId: 'ruta-p10',
      ),
    ]);

    final ahora = DateTime.now();
    _viajesActivos.addAll([
      ViajeBusActivo(
        id: 'viaje-e21-01',
        rutaId: 'ruta-e21',
        empresaId: 'emp-001',
        conductorId: 'cb-001',
        latitud: 3.4480,
        longitud: -76.5325,
        velocidadKmh: 34.0,
        rumboGrados: 185.0,
        estado: 'en_curso',
        iniciadoEn: ahora.subtract(const Duration(minutes: 14)),
        finTurnoEn: ahora.add(const Duration(hours: 4)),
        ultimaActualizacion: ahora,
      ),
      ViajeBusActivo(
        id: 'viaje-p10-01',
        rutaId: 'ruta-p10',
        empresaId: 'emp-001',
        conductorId: 'cb-003',
        latitud: 3.4350,
        longitud: -76.5410,
        velocidadKmh: 28.0,
        rumboGrados: 210.0,
        estado: 'en_curso',
        iniciadoEn: ahora.subtract(const Duration(minutes: 9)),
        finTurnoEn: ahora.add(const Duration(hours: 3)),
        ultimaActualizacion: ahora,
      ),
    ]);
  }

  Future<void> _esperar() async {
    if (retardoSimulado > Duration.zero) {
      await Future<void>.delayed(retardoSimulado);
    }
  }

  @override
  Future<TableroFlota> obtenerTableroFlota() async {
    await _esperar();
    final habilitados = _conductores.where((c) => c.activo).length;
    return TableroFlota(
      empresaId: 'emp-001',
      totalConductores: _conductores.length,
      conductoresHabilitados: habilitados,
      conductoresEnRuta: _viajesActivos.length,
      viajesActivos: List.unmodifiable(_viajesActivos),
    );
  }

  @override
  Future<List<ConductorBus>> listarConductores() async {
    await _esperar();
    return List.unmodifiable(_conductores);
  }

  @override
  Future<ConductorBus> crearConductor({
    required String cedula,
    required String nombre,
    required List<TurnoHorario> horariosTurno,
    String? rutaHabitualId,
  }) async {
    await _esperar();
    final existe = _conductores.any((c) => c.cedula == cedula.trim());
    if (existe) {
      throw const ExcepcionApi(
        mensaje: 'Ya existe un conductor registrado con esa cédula en tu empresa.',
        codigoEstado: 409,
      );
    }
    _secuencia += 1;
    final nuevo = ConductorBus(
      id: 'cb-$_secuencia',
      empresaId: 'emp-001',
      cedula: cedula.trim(),
      nombre: nombre.trim(),
      horariosTurno: horariosTurno,
      rutaHabitualId: rutaHabitualId,
    );
    _conductores.insert(0, nuevo);
    return nuevo;
  }

  @override
  Future<ConductorBus> desactivarConductor(String conductorId) async {
    await _esperar();
    final indice = _conductores.indexWhere((c) => c.id == conductorId);
    if (indice == -1) {
      throw const ExcepcionApi(
        mensaje: 'No encontramos el conductor seleccionado.',
        codigoEstado: 404,
      );
    }
    final actualizado = _conductores[indice].copiarCon(activo: false);
    _conductores[indice] = actualizado;
    return actualizado;
  }

  @override
  Future<List<RutaBus>> listarRutas() async {
    await _esperar();
    return List.unmodifiable(_rutas);
  }

  @override
  Future<RutaBus> crearRuta({
    required String nombre,
    required String origen,
    required String destino,
    required int tarifaCop,
    required int duracionEstimadaMin,
    required bool usaParadas,
    required List<CoordenadaGeo> geometria,
    List<ParadaBus> paradas = const [],
  }) async {
    await _esperar();
    _secuencia += 1;
    final nueva = RutaBus(
      id: 'ruta-$_secuencia',
      empresaId: 'emp-001',
      nombre: nombre.trim(),
      origen: origen.trim(),
      destino: destino.trim(),
      tarifaCop: tarifaCop,
      geometria: geometria,
      geometriaVigente: geometria,
      duracionEstimadaMin: duracionEstimadaMin,
      usaParadas: usaParadas,
      paradas: paradas,
    );
    _rutas.insert(0, nueva);
    return nueva;
  }

  @override
  Future<RutaBus> configurarDesvio({
    required String rutaId,
    required bool activo,
    required String motivo,
    List<CoordenadaGeo>? geometriaAlterna,
    List<ParadaBus> paradasAlternas = const [],
  }) async {
    await _esperar();
    final indice = _rutas.indexWhere((r) => r.id == rutaId);
    if (indice == -1) {
      throw const ExcepcionApi(
        mensaje: 'No encontramos la ruta para configurar el desvío.',
        codigoEstado: 404,
      );
    }
    final previa = _rutas[indice];
    final geomDesvio = geometriaAlterna ??
        previa.geometria
            .map(
              (p) => CoordenadaGeo(
                latitud: p.latitud + 0.004,
                longitud: p.longitud - 0.004,
              ),
            )
            .toList();

    final actualizada = RutaBus(
      id: previa.id,
      empresaId: previa.empresaId,
      nombre: previa.nombre,
      origen: previa.origen,
      destino: previa.destino,
      tarifaCop: previa.tarifaCop,
      geometria: previa.geometria,
      geometriaVigente: activo ? geomDesvio : previa.geometria,
      duracionEstimadaMin: previa.duracionEstimadaMin,
      usaParadas: previa.usaParadas,
      paradas: previa.paradas,
      desvioActivo: activo
          ? DesvioRuta(
              motivo: motivo.trim().isEmpty
                  ? 'Desvío operativo por cierre vial'
                  : motivo.trim(),
              geometria: geomDesvio,
              paradasAlternas: paradasAlternas,
              activo: true,
            )
          : null,
      conductoresAsignados: previa.conductoresAsignados,
      activa: previa.activa,
    );
    _rutas[indice] = actualizada;
    return actualizada;
  }

  @override
  Future<ViajeBusActivo?> obtenerViajeActivoConductor() async {
    await _esperar();
    return _viajeConductorActual;
  }

  @override
  Future<List<TurnoHorario>> obtenerTurnosConductorActual(String cedula) async {
    await _esperar();
    final coincidencia = _conductores.where((c) => c.cedula == cedula);
    if (coincidencia.isNotEmpty) {
      return coincidencia.first.horariosTurno;
    }
    return const [TurnoHorario(horaInicio: '05:00', horaFin: '22:00')];
  }

  @override
  Future<ViajeBusActivo> iniciarViajeConductor({
    required String rutaId,
    required double latitudInicial,
    required double longitudInicial,
    required List<TurnoHorario> turnosConductor,
    DateTime? ahora,
  }) async {
    await _esperar();
    final ruta = _rutas.firstWhere(
      (r) => r.id == rutaId,
      orElse: () => throw const ExcepcionApi(
        mensaje: 'Selecciona una ruta válida de tu empresa.',
        codigoEstado: 404,
      ),
    );

    final validacion = ValidadorTurnoConductor.evaluar(
      turnos: turnosConductor,
      duracionEstimadaMin: ruta.duracionEstimadaMin,
      ahora: ahora,
    );
    if (!validacion.permitido) {
      throw ExcepcionApi(
        mensaje: validacion.mensaje,
        codigoEstado: 403,
        codigoInterno: 'TURNO_NO_PERMITIDO',
      );
    }

    _secuencia += 1;
    final momento = ahora ?? DateTime.now();
    final viaje = ViajeBusActivo(
      id: 'viaje-cond-$_secuencia',
      rutaId: ruta.id,
      empresaId: ruta.empresaId,
      conductorId: 'cb-001',
      latitud: latitudInicial,
      longitud: longitudInicial,
      velocidadKmh: 24.5,
      rumboGrados: 180.0,
      estado: 'en_curso',
      iniciadoEn: momento,
      finTurnoEn: validacion.finTurno ?? momento.add(const Duration(hours: 6)),
      ultimaActualizacion: momento,
    );
    _viajeConductorActual = viaje;
    _viajesActivos.removeWhere((v) => v.conductorId == viaje.conductorId);
    _viajesActivos.insert(0, viaje);
    return viaje;
  }

  @override
  Future<ViajeBusActivo> enviarTelemetriaConductor({
    required double latitud,
    required double longitud,
    required double velocidadKmh,
    required double rumboGrados,
  }) async {
    await _esperar();
    final actual = _viajeConductorActual;
    if (actual == null) {
      throw const ExcepcionApi(
        mensaje: 'No tienes una ruta iniciada para enviar telemetría GPS.',
        codigoEstado: 400,
      );
    }
    final actualizado = ViajeBusActivo(
      id: actual.id,
      rutaId: actual.rutaId,
      empresaId: actual.empresaId,
      conductorId: actual.conductorId,
      latitud: latitud,
      longitud: longitud,
      velocidadKmh: velocidadKmh,
      rumboGrados: rumboGrados,
      estado: 'en_curso',
      iniciadoEn: actual.iniciadoEn,
      finTurnoEn: actual.finTurnoEn,
      ultimaActualizacion: DateTime.now(),
    );
    _viajeConductorActual = actualizado;
    final idx = _viajesActivos.indexWhere((v) => v.id == actual.id);
    if (idx != -1) _viajesActivos[idx] = actualizado;
    return actualizado;
  }

  @override
  Future<ViajeBusActivo> finalizarViajeConductor() async {
    await _esperar();
    final actual = _viajeConductorActual;
    if (actual == null) {
      throw const ExcepcionApi(
        mensaje: 'No hay una ruta activa para finalizar.',
        codigoEstado: 400,
      );
    }
    final finalizado = ViajeBusActivo(
      id: actual.id,
      rutaId: actual.rutaId,
      empresaId: actual.empresaId,
      conductorId: actual.conductorId,
      latitud: actual.latitud,
      longitud: actual.longitud,
      velocidadKmh: 0,
      rumboGrados: actual.rumboGrados,
      estado: 'finalizado',
      iniciadoEn: actual.iniciadoEn,
      finTurnoEn: actual.finTurnoEn,
      finalizadoEn: DateTime.now(),
      ultimaActualizacion: DateTime.now(),
    );
    _viajeConductorActual = null;
    _viajesActivos.removeWhere((v) => v.id == actual.id);
    return finalizado;
  }

  @override
  Future<List<FichaBusEnVivo>> buscarBusesPorDestino({
    required double latPasajero,
    required double lonPasajero,
    required double latDestino,
    required double lonDestino,
    String? textoDestino,
  }) async {
    await _esperar();
    final filtro = (textoDestino ?? '').trim().toLowerCase();
    final fichas = <FichaBusEnVivo>[];

    for (var i = 0; i < _viajesActivos.length; i++) {
      final viaje = _viajesActivos[i];
      final ruta = _rutas.firstWhere(
        (r) => r.id == viaje.rutaId,
        orElse: () => _rutas.first,
      );
      if (filtro.isNotEmpty) {
        final coincide = ruta.destino.toLowerCase().contains(filtro) ||
            ruta.nombre.toLowerCase().contains(filtro) ||
            ruta.origen.toLowerCase().contains(filtro);
        if (!coincide) continue;
      }

      final etaMin = i == 0 ? 4.8 : 2.9;
      fichas.add(
        FichaBusEnVivo(
          viaje: viaje,
          rutaId: ruta.id,
          nombreRuta: ruta.nombre,
          origen: ruta.origen,
          destino: ruta.destino,
          tarifaCop: ruta.tarifaCop,
          nombreEmpresa: 'Transportes del Valle S.A.S.',
          usaParadas: ruta.usaParadas,
          paradas: ruta.usaParadas ? ruta.paradas : const [],
          geometriaVigente: ruta.geometriaVigente,
          tieneDesvioActivo: ruta.tieneDesvioActivo,
          motivoDesvio: ruta.desvioActivo?.motivo,
          eta: EstimacionLlegada(
            distanciaMetros: etaMin * 380,
            duracionSegundos: etaMin * 60,
            etaMinutos: etaMin,
            motorUtilizado: 'osrm-osm',
            umbralAlertaVoz: etaMin <= 1
                ? 1
                : etaMin <= 3
                    ? 3
                    : etaMin <= 5
                        ? 5
                        : null,
          ),
        ),
      );
    }

    return fichas;
  }
}

/// Proveedor del cliente HTTP dedicado al microservicio `flota_bus_gtfs` (8002).
final proveedorClienteApiFlota = Provider<ClienteApi>((ref) {
  final almacen = ref.watch(proveedorAlmacenSesion);
  final cliente = ClienteApi(
    urlBase: ConfiguracionEntorno.urlApiFlotaBus,
    obtenerTokenAcceso: () => almacen.tokenAcceso,
    renovarSesion: ref.watch(proveedorRenovadorSesion).renovar,
  );
  ref.onDispose(cliente.cerrar);
  return cliente;
});

/// Proveedor del repositorio de flota de buses (HTTP o simulado).
final proveedorRepositorioFlotaBus = Provider<RepositorioFlotaBus>((ref) {
  if (ConfiguracionEntorno.usarModoSimulado) {
    return RepositorioFlotaBusSimulado();
  }
  return RepositorioFlotaBusHttp(
    clienteApi: ref.watch(proveedorClienteApiFlota),
  );
});
