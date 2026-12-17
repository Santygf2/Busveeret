/// Anomalías operativas reportadas por un Conductor de Bus (activas de inmediato).
enum TipoIncidenteConductor {
  tranconFuerte('trancon_fuerte', 'Trancón fuerte'),
  accidente('accidente', 'Accidente en vía'),
  fallaVehiculo('falla_vehiculo', 'Falla del vehículo');

  const TipoIncidenteConductor(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;
}

/// Incidentes colaborativos reportados por un Pasajero (regla 5 min / <= 30 m).
enum TipoIncidentePasajero {
  choque('choque', 'Choque'),
  fallaBus('falla_bus', 'Falla en el bus'),
  busParado('bus_parado', 'Bus detenido');

  const TipoIncidentePasajero(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;
}

/// Estado del ciclo de vida de un reporte de incidente.
enum EstadoReporteIncidente {
  pendienteValidacion('pendiente_validacion', 'Validando (5 min / 30 m)'),
  activo('activo', 'Alerta activa'),
  descartado('descartado', 'Descartado'),
  expirado('expirado', 'Expirado');

  const EstadoReporteIncidente(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EstadoReporteIncidente desdeApi(String valor) =>
      EstadoReporteIncidente.values.firstWhere(
        (e) => e.valorApi == valor,
        orElse: () => EstadoReporteIncidente.pendienteValidacion,
      );
}

/// Reporte de anomalía de conductor o incidente colaborativo de pasajero.
class ReporteIncidente {
  const ReporteIncidente({
    required this.id,
    required this.viajeBusId,
    required this.rutaId,
    required this.origen,
    required this.tipoIncidente,
    this.descripcion,
    required this.latitud,
    required this.longitud,
    required this.estado,
    this.motivoResolucion,
  });

  final String id;
  final String viajeBusId;
  final String rutaId;
  final String origen;
  final String tipoIncidente;
  final String? descripcion;
  final double latitud;
  final double longitud;
  final EstadoReporteIncidente estado;
  final String? motivoResolucion;

  String get etiquetaTipo {
    return switch (tipoIncidente) {
      'trancon_fuerte' => 'Trancón fuerte',
      'accidente' => 'Accidente en vía',
      'falla_vehiculo' => 'Falla del vehículo',
      'choque' => 'Choque',
      'falla_bus' => 'Falla en el bus',
      'bus_parado' => 'Bus detenido',
      _ => tipoIncidente,
    };
  }

  factory ReporteIncidente.desdeJson(Map<String, dynamic> json) {
    return ReporteIncidente(
      id: json['id']?.toString() ?? '',
      viajeBusId: json['viaje_bus_id']?.toString() ?? '',
      rutaId: json['ruta_id']?.toString() ?? '',
      origen: json['origen']?.toString() ?? 'pasajero',
      tipoIncidente: json['tipo_incidente']?.toString() ?? '',
      descripcion: json['descripcion']?.toString(),
      latitud: (json['latitud'] as num?)?.toDouble() ?? 0,
      longitud: (json['longitud'] as num?)?.toDouble() ?? 0,
      estado: EstadoReporteIncidente.desdeApi(
        json['estado']?.toString() ?? 'pendiente_validacion',
      ),
      motivoResolucion: json['motivo_resolucion']?.toString(),
    );
  }
}

/// Ruta o parada real recomendada por el Asistente IA desde MongoDB/GTFS.
class ParadaRecomendada {
  const ParadaRecomendada({
    required this.rutaId,
    required this.nombreRuta,
    required this.origen,
    required this.destino,
    this.paradaCercana,
    required this.distanciaMetros,
  });

  final String rutaId;
  final String nombreRuta;
  final String origen;
  final String destino;
  final String? paradaCercana;
  final double distanciaMetros;

  factory ParadaRecomendada.desdeJson(Map<String, dynamic> json) {
    return ParadaRecomendada(
      rutaId: json['ruta_id']?.toString() ?? '',
      nombreRuta: json['nombre_ruta']?.toString() ?? '',
      origen: json['origen']?.toString() ?? '',
      destino: json['destino']?.toString() ?? '',
      paradaCercana: json['parada_cercana']?.toString(),
      distanciaMetros: (json['distancia_metros'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// Respuesta estructurada del endpoint `/asistente-ia/consultar`.
class RespuestaConsultaIa {
  const RespuestaConsultaIa({
    required this.respuesta,
    required this.esDominioTransporte,
    required this.proveedor,
    required this.paradasRecomendadas,
  });

  final String respuesta;
  final bool esDominioTransporte;
  final String proveedor;
  final List<ParadaRecomendada> paradasRecomendadas;

  factory RespuestaConsultaIa.desdeJson(Map<String, dynamic> json) {
    final paradas = (json['paradas_recomendadas'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ParadaRecomendada.desdeJson)
        .toList();
    return RespuestaConsultaIa(
      respuesta: json['respuesta']?.toString() ?? '',
      esDominioTransporte: json['es_dominio_transporte'] as bool? ?? true,
      proveedor: json['proveedor']?.toString() ?? 'gemini',
      paradasRecomendadas: paradas,
    );
  }
}
