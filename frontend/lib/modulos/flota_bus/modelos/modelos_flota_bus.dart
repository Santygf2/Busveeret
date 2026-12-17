/// Punto geográfico WGS84 compatible con GeoJSON `[longitud, latitud]`.
class CoordenadaGeo {
  const CoordenadaGeo({
    required this.latitud,
    required this.longitud,
  });

  final double latitud;
  final double longitud;

  static List<CoordenadaGeo> listaDesdeGeoJson(Map<String, dynamic>? geoJson) {
    if (geoJson == null) return const [];
    final coords = geoJson['coordinates'] as List<dynamic>? ?? const [];
    final resultado = <CoordenadaGeo>[];
    for (final punto in coords) {
      if (punto is List && punto.length >= 2) {
        final lon = (punto[0] as num?)?.toDouble();
        final lat = (punto[1] as num?)?.toDouble();
        if (lat != null && lon != null) {
          resultado.add(CoordenadaGeo(latitud: lat, longitud: lon));
        }
      }
    }
    return resultado;
  }

  static Map<String, dynamic> listaAGeoJsonLineString(
    List<CoordenadaGeo> puntos,
  ) {
    return {
      'type': 'LineString',
      'coordinates': puntos.map((p) => [p.longitud, p.latitud]).toList(),
    };
  }
}

/// Turno de trabajo asignado a un conductor de bus (formato 24h HH:MM).
class TurnoHorario {
  const TurnoHorario({
    required this.horaInicio,
    required this.horaFin,
    this.diaSemana,
  });

  final String horaInicio;
  final String horaFin;

  /// `0` = lunes .. `6` = domingo. `null` aplica todos los días.
  final int? diaSemana;

  String get etiqueta => '$horaInicio – $horaFin';

  factory TurnoHorario.desdeJson(Map<String, dynamic> json) {
    return TurnoHorario(
      horaInicio: json['hora_inicio']?.toString() ?? '06:00',
      horaFin: json['hora_fin']?.toString() ?? '14:00',
      diaSemana: (json['dia_semana'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> aJson() => {
        'hora_inicio': horaInicio,
        'hora_fin': horaFin,
        'dia_semana': diaSemana,
      };
}

/// Resultado de validar si un conductor puede iniciar una ruta según su turno.
class ResultadoValidacionTurno {
  const ResultadoValidacionTurno({
    required this.permitido,
    required this.mensaje,
    this.finTurno,
  });

  final bool permitido;
  final String mensaje;
  final DateTime? finTurno;
}

/// Regla estricta de inicio de ruta (OpenSpec 02):
/// - Solo se permite iniciar desde **10 minutos antes** del inicio del turno.
/// - Se bloquea si `ahora + duracionEstimadaMin > finTurno`.
abstract final class ValidadorTurnoConductor {
  static const int margenAnticipacionMinutos = 10;

  static ResultadoValidacionTurno evaluar({
    required List<TurnoHorario> turnos,
    required int duracionEstimadaMin,
    DateTime? ahora,
  }) {
    final momento = ahora ?? DateTime.now();
    if (turnos.isEmpty) {
      return const ResultadoValidacionTurno(
        permitido: false,
        mensaje: 'No tienes un turno asignado por tu empresa para hoy.',
      );
    }

    final diaActual = momento.weekday - 1; // 0=lunes .. 6=domingo
    final turnosHoy = turnos.where(
      (t) => t.diaSemana == null || t.diaSemana == diaActual,
    );

    if (turnosHoy.isEmpty) {
      return const ResultadoValidacionTurno(
        permitido: false,
        mensaje: 'Hoy no tienes turno programado. Consulta con tu empresa.',
      );
    }

    String? motivoBloqueo;
    for (final turno in turnosHoy) {
      final inicio = _combinarHora(momento, turno.horaInicio);
      var fin = _combinarHora(momento, turno.horaFin);
      if (!fin.isAfter(inicio)) {
        fin = fin.add(const Duration(days: 1));
      }

      final ventanaInicio = inicio.subtract(
        const Duration(minutes: margenAnticipacionMinutos),
      );

      if (momento.isBefore(ventanaInicio)) {
        motivoBloqueo =
            'Tu turno (${turno.etiqueta}) permite iniciar solo desde 10 minutos antes.';
        continue;
      }

      if (momento.isAfter(fin)) {
        motivoBloqueo = 'Tu turno (${turno.etiqueta}) ya finalizó.';
        continue;
      }

      final finEstimadoRuta = momento.add(Duration(minutes: duracionEstimadaMin));
      if (finEstimadoRuta.isAfter(fin)) {
        motivoBloqueo =
            'No alcanzas a terminar esta ruta ($duracionEstimadaMin min) antes del fin de tu turno (${turno.horaFin}).';
        continue;
      }

      return ResultadoValidacionTurno(
        permitido: true,
        mensaje:
            'Turno habilitado (${turno.etiqueta}). Finalizas antes de las ${turno.horaFin}.',
        finTurno: fin,
      );
    }

    return ResultadoValidacionTurno(
      permitido: false,
      mensaje: motivoBloqueo ??
          'Horario fuera de la ventana autorizada para iniciar ruta.',
    );
  }

  static DateTime _combinarHora(DateTime base, String hhmm) {
    final partes = hhmm.split(':');
    final hora = partes.isNotEmpty ? (int.tryParse(partes[0]) ?? 0) : 0;
    final minuto = partes.length > 1 ? (int.tryParse(partes[1]) ?? 0) : 0;
    return DateTime(base.year, base.month, base.day, hora, minuto);
  }
}

/// Conductor de bus administrado desde el Dashboard Empresa.
class ConductorBus {
  const ConductorBus({
    required this.id,
    required this.empresaId,
    required this.cedula,
    required this.nombre,
    required this.horariosTurno,
    this.rutaHabitualId,
    this.activo = true,
  });

  final String id;
  final String empresaId;
  final String cedula;
  final String nombre;
  final List<TurnoHorario> horariosTurno;
  final String? rutaHabitualId;
  final bool activo;

  factory ConductorBus.desdeJson(Map<String, dynamic> json) {
    final turnos = (json['horarios_turno'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(TurnoHorario.desdeJson)
        .toList();
    return ConductorBus(
      id: json['id']?.toString() ?? '',
      empresaId: json['empresa_id']?.toString() ?? '',
      cedula: json['cedula']?.toString() ?? '',
      nombre: json['nombre']?.toString() ?? '',
      horariosTurno: turnos,
      rutaHabitualId: json['ruta_habitual_id']?.toString(),
      activo: json['activo'] as bool? ?? true,
    );
  }

  ConductorBus copiarCon({
    String? nombre,
    List<TurnoHorario>? horariosTurno,
    String? rutaHabitualId,
    bool? activo,
  }) {
    return ConductorBus(
      id: id,
      empresaId: empresaId,
      cedula: cedula,
      nombre: nombre ?? this.nombre,
      horariosTurno: horariosTurno ?? this.horariosTurno,
      rutaHabitualId: rutaHabitualId ?? this.rutaHabitualId,
      activo: activo ?? this.activo,
    );
  }
}

/// Parada autorizada opcional en una ruta de bus.
class ParadaBus {
  const ParadaBus({
    this.id,
    required this.nombre,
    required this.latitud,
    required this.longitud,
    required this.orden,
    this.referencia,
  });

  final String? id;
  final String nombre;
  final double latitud;
  final double longitud;
  final int orden;
  final String? referencia;

  factory ParadaBus.desdeJson(Map<String, dynamic> json) {
    return ParadaBus(
      id: json['id']?.toString(),
      nombre: json['nombre']?.toString() ?? '',
      latitud: (json['latitud'] as num?)?.toDouble() ?? 0,
      longitud: (json['longitud'] as num?)?.toDouble() ?? 0,
      orden: (json['orden'] as num?)?.toInt() ?? 1,
      referencia: json['referencia']?.toString(),
    );
  }

  Map<String, dynamic> aJson() => {
        if (id != null) 'id': id,
        'nombre': nombre,
        'latitud': latitud,
        'longitud': longitud,
        'orden': orden,
        if (referencia != null) 'referencia': referencia,
      };
}

/// Desvío temporal activo por eventos o cierres viales.
class DesvioRuta {
  const DesvioRuta({
    required this.motivo,
    required this.geometria,
    this.paradasAlternas = const [],
    required this.activo,
  });

  final String motivo;
  final List<CoordenadaGeo> geometria;
  final List<ParadaBus> paradasAlternas;
  final bool activo;

  factory DesvioRuta.desdeJson(Map<String, dynamic> json) {
    final paradas = (json['paradas_alternas'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ParadaBus.desdeJson)
        .toList();
    return DesvioRuta(
      motivo: json['motivo']?.toString() ?? '',
      geometria: CoordenadaGeo.listaDesdeGeoJson(
        json['geometria'] as Map<String, dynamic>?,
      ),
      paradasAlternas: paradas,
      activo: json['activo'] as bool? ?? false,
    );
  }
}

/// Ruta habitual de bus con trazado GeoJSON, paradas opcionales y desvío vigente.
class RutaBus {
  const RutaBus({
    required this.id,
    required this.empresaId,
    required this.nombre,
    required this.origen,
    required this.destino,
    required this.tarifaCop,
    required this.geometria,
    required this.geometriaVigente,
    required this.duracionEstimadaMin,
    required this.usaParadas,
    this.paradas = const [],
    this.desvioActivo,
    this.conductoresAsignados = const [],
    this.activa = true,
  });

  final String id;
  final String empresaId;
  final String nombre;
  final String origen;
  final String destino;
  final int tarifaCop;
  final List<CoordenadaGeo> geometria;
  final List<CoordenadaGeo> geometriaVigente;
  final int duracionEstimadaMin;
  final bool usaParadas;
  final List<ParadaBus> paradas;
  final DesvioRuta? desvioActivo;
  final List<String> conductoresAsignados;
  final bool activa;

  bool get tieneDesvioActivo => desvioActivo?.activo == true;

  factory RutaBus.desdeJson(Map<String, dynamic> json) {
    final geom = CoordenadaGeo.listaDesdeGeoJson(
      json['geometria'] as Map<String, dynamic>?,
    );
    final geomVigente = CoordenadaGeo.listaDesdeGeoJson(
      json['geometria_vigente'] as Map<String, dynamic>?,
    );
    final paradas = (json['paradas'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ParadaBus.desdeJson)
        .toList();
    final desvioJson = json['desvio_activo'] as Map<String, dynamic>?;

    return RutaBus(
      id: json['id']?.toString() ?? '',
      empresaId: json['empresa_id']?.toString() ?? '',
      nombre: json['nombre']?.toString() ?? '',
      origen: json['origen']?.toString() ?? '',
      destino: json['destino']?.toString() ?? '',
      tarifaCop: (json['tarifa_cop'] as num?)?.toInt() ?? 0,
      geometria: geom,
      geometriaVigente: geomVigente.isEmpty ? geom : geomVigente,
      duracionEstimadaMin: (json['duracion_estimada_min'] as num?)?.toInt() ?? 45,
      usaParadas: json['usa_paradas'] as bool? ?? false,
      paradas: paradas,
      desvioActivo:
          desvioJson == null ? null : DesvioRuta.desdeJson(desvioJson),
      conductoresAsignados:
          (json['conductores_asignados'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      activa: json['activa'] as bool? ?? true,
    );
  }
}

/// Estado en tiempo real de un viaje de bus (GTFS-RT).
class ViajeBusActivo {
  const ViajeBusActivo({
    required this.id,
    required this.rutaId,
    required this.empresaId,
    required this.conductorId,
    required this.latitud,
    required this.longitud,
    required this.velocidadKmh,
    required this.rumboGrados,
    required this.estado,
    required this.iniciadoEn,
    required this.finTurnoEn,
    this.finalizadoEn,
    required this.ultimaActualizacion,
  });

  final String id;
  final String rutaId;
  final String empresaId;
  final String conductorId;
  final double latitud;
  final double longitud;
  final double velocidadKmh;
  final double rumboGrados;
  final String estado;
  final DateTime iniciadoEn;
  final DateTime finTurnoEn;
  final DateTime? finalizadoEn;
  final DateTime ultimaActualizacion;

  factory ViajeBusActivo.desdeJson(Map<String, dynamic> json) {
    DateTime parseFecha(String? valor) =>
        valor == null ? DateTime.now() : (DateTime.tryParse(valor) ?? DateTime.now());
    final fin = json['finalizado_en']?.toString();
    return ViajeBusActivo(
      id: json['id']?.toString() ?? '',
      rutaId: json['ruta_id']?.toString() ?? '',
      empresaId: json['empresa_id']?.toString() ?? '',
      conductorId: json['conductor_id']?.toString() ?? '',
      latitud: (json['latitud'] as num?)?.toDouble() ?? 0,
      longitud: (json['longitud'] as num?)?.toDouble() ?? 0,
      velocidadKmh: (json['velocidad_kmh'] as num?)?.toDouble() ?? 0,
      rumboGrados: (json['rumbo_grados'] as num?)?.toDouble() ?? 0,
      estado: json['estado']?.toString() ?? 'en_curso',
      iniciadoEn: parseFecha(json['iniciado_en']?.toString()),
      finTurnoEn: parseFecha(json['fin_turno_en']?.toString()),
      finalizadoEn: fin == null ? null : DateTime.tryParse(fin),
      ultimaActualizacion: parseFecha(json['ultima_actualizacion']?.toString()),
    );
  }
}

/// Resumen en vivo para el Dashboard de Empresa.
class TableroFlota {
  const TableroFlota({
    required this.empresaId,
    required this.totalConductores,
    required this.conductoresHabilitados,
    required this.conductoresEnRuta,
    required this.viajesActivos,
  });

  final String empresaId;
  final int totalConductores;
  final int conductoresHabilitados;
  final int conductoresEnRuta;
  final List<ViajeBusActivo> viajesActivos;

  factory TableroFlota.desdeJson(Map<String, dynamic> json) {
    final viajes = (json['viajes_activos'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ViajeBusActivo.desdeJson)
        .toList();
    return TableroFlota(
      empresaId: json['empresa_id']?.toString() ?? '',
      totalConductores: (json['total_conductores'] as num?)?.toInt() ?? 0,
      conductoresHabilitados:
          (json['conductores_habilitados'] as num?)?.toInt() ?? 0,
      conductoresEnRuta: (json['conductores_en_ruta'] as num?)?.toInt() ?? 0,
      viajesActivos: viajes,
    );
  }
}

/// Estimación de llegada calculada por OSRM/Valhalla (o fallback Haversine).
class EstimacionLlegada {
  const EstimacionLlegada({
    required this.distanciaMetros,
    required this.duracionSegundos,
    required this.etaMinutos,
    required this.motorUtilizado,
    this.umbralAlertaVoz,
  });

  final double distanciaMetros;
  final double duracionSegundos;
  final double etaMinutos;
  final String motorUtilizado;
  final int? umbralAlertaVoz;

  factory EstimacionLlegada.desdeJson(Map<String, dynamic> json) {
    return EstimacionLlegada(
      distanciaMetros: (json['distancia_metros'] as num?)?.toDouble() ?? 0,
      duracionSegundos: (json['duracion_segundos'] as num?)?.toDouble() ?? 0,
      etaMinutos: (json['eta_minutos'] as num?)?.toDouble() ?? 0,
      motorUtilizado: json['motor_utilizado']?.toString() ?? 'osrm',
      umbralAlertaVoz: (json['umbral_alerta_voz'] as num?)?.toInt(),
    );
  }
}

/// Ficha completa de un bus en vivo para la vista del Pasajero.
class FichaBusEnVivo {
  const FichaBusEnVivo({
    required this.viaje,
    required this.rutaId,
    required this.nombreRuta,
    required this.origen,
    required this.destino,
    required this.tarifaCop,
    required this.nombreEmpresa,
    required this.usaParadas,
    required this.paradas,
    required this.geometriaVigente,
    required this.tieneDesvioActivo,
    this.motivoDesvio,
    required this.eta,
  });

  final ViajeBusActivo viaje;
  final String rutaId;
  final String nombreRuta;
  final String origen;
  final String destino;
  final int tarifaCop;
  final String nombreEmpresa;
  final bool usaParadas;
  final List<ParadaBus> paradas;
  final List<CoordenadaGeo> geometriaVigente;
  final bool tieneDesvioActivo;
  final String? motivoDesvio;
  final EstimacionLlegada eta;

  factory FichaBusEnVivo.desdeJson(Map<String, dynamic> json) {
    final paradas = (json['paradas'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ParadaBus.desdeJson)
        .toList();
    return FichaBusEnVivo(
      viaje: ViajeBusActivo.desdeJson(
        (json['viaje'] as Map<String, dynamic>?) ?? const {},
      ),
      rutaId: json['ruta_id']?.toString() ?? '',
      nombreRuta: json['nombre_ruta']?.toString() ?? '',
      origen: json['origen']?.toString() ?? '',
      destino: json['destino']?.toString() ?? '',
      tarifaCop: (json['tarifa_cop'] as num?)?.toInt() ?? 0,
      nombreEmpresa: json['nombre_empresa']?.toString() ?? '',
      usaParadas: json['usa_paradas'] as bool? ?? false,
      paradas: paradas,
      geometriaVigente: CoordenadaGeo.listaDesdeGeoJson(
        json['geometria_vigente'] as Map<String, dynamic>?,
      ),
      tieneDesvioActivo: json['tiene_desvio_activo'] as bool? ?? false,
      motivoDesvio: json['motivo_desvio']?.toString(),
      eta: EstimacionLlegada.desdeJson(
        (json['eta'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}
