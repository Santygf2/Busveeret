import '../../flota_bus/modelos/modelos_flota_bus.dart';

/// Especies de mascotas soportadas en el MVP (coincide con `viajes_particulares`).
enum EspecieMascota {
  perro('perro', 'Perro'),
  gato('gato', 'Gato'),
  otro('otro', 'Otro');

  const EspecieMascota(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EspecieMascota desdeApi(String valor) =>
      EspecieMascota.values.firstWhere(
        (e) => e.valorApi == valor,
        orElse: () => EspecieMascota.perro,
      );
}

/// Clasificación de tamaño de mascota para filtrado por política del conductor.
enum TamanoMascota {
  pequeno('pequeno', 'Pequeño', 1),
  mediano('mediano', 'Mediano', 2),
  grande('grande', 'Grande', 3);

  const TamanoMascota(this.valorApi, this.etiqueta, this.orden);

  final String valorApi;
  final String etiqueta;
  final int orden;

  static TamanoMascota desdeApi(String valor) =>
      TamanoMascota.values.firstWhere(
        (t) => t.valorApi == valor,
        orElse: () => TamanoMascota.pequeno,
      );
}

/// Tipos de vehículos particulares soportados.
enum TipoVehiculoParticular {
  carro('carro', 'Carro'),
  camioneta('camioneta', 'Camioneta'),
  buseta('buseta', 'Buseta');

  const TipoVehiculoParticular(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static TipoVehiculoParticular desdeApi(String valor) =>
      TipoVehiculoParticular.values.firstWhere(
        (t) => t.valorApi == valor,
        orElse: () => TipoVehiculoParticular.carro,
      );
}

/// Modalidad de publicación de ruta particular.
enum TipoRutaParticular {
  enCurso('en_curso', 'En curso ahora'),
  programada('programada', 'Programada');

  const TipoRutaParticular(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static TipoRutaParticular desdeApi(String valor) =>
      TipoRutaParticular.values.firstWhere(
        (t) => t.valorApi == valor,
        orElse: () => TipoRutaParticular.enCurso,
      );
}

/// Ciclo de vida de una reserva particular.
enum EstadoReservaParticular {
  pendiente('pendiente', 'Pendiente'),
  aceptada('aceptada', 'Confirmada'),
  rechazada('rechazada', 'Rechazada'),
  cancelada('cancelada', 'Cancelada'),
  completada('completada', 'Descenso registrado');

  const EstadoReservaParticular(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EstadoReservaParticular desdeApi(String valor) =>
      EstadoReservaParticular.values.firstWhere(
        (e) => e.valorApi == valor,
        orElse: () => EstadoReservaParticular.pendiente,
      );
}

/// Archivo de foto del carnet de vacunas seleccionado en el dispositivo.
class FotoCarnetLocal {
  const FotoCarnetLocal({
    required this.nombreArchivo,
    required this.bytes,
  });

  final String nombreArchivo;
  final List<int> bytes;
}

/// Perfil de mascota del pasajero con foto obligatoria del carnet de vacunas.
class Mascota {
  const Mascota({
    required this.id,
    required this.usuarioId,
    required this.nombre,
    required this.especie,
    required this.raza,
    required this.tamano,
    required this.pesoKg,
    required this.urlCarnetVacunas,
  });

  final String id;
  final String usuarioId;
  final String nombre;
  final EspecieMascota especie;
  final String raza;
  final TamanoMascota tamano;
  final double pesoKg;
  final String urlCarnetVacunas;

  factory Mascota.desdeJson(Map<String, dynamic> json) {
    return Mascota(
      id: json['id']?.toString() ?? '',
      usuarioId: json['usuario_id']?.toString() ?? '',
      nombre: json['nombre']?.toString() ?? '',
      especie: EspecieMascota.desdeApi(json['especie']?.toString() ?? 'perro'),
      raza: json['raza']?.toString() ?? '',
      tamano: TamanoMascota.desdeApi(json['tamano']?.toString() ?? 'pequeno'),
      pesoKg: (json['peso_kg'] as num?)?.toDouble() ?? 5.0,
      urlCarnetVacunas: json['url_carnet_vacunas']?.toString() ?? '',
    );
  }
}

/// Política de admisión de mascotas en un vehículo particular.
class PoliticaMascotas {
  const PoliticaMascotas({
    this.aceptaMascotas = false,
    this.especiesPermitidas = const [],
    this.tamanoMaximo,
  });

  final bool aceptaMascotas;
  final List<EspecieMascota> especiesPermitidas;
  final TamanoMascota? tamanoMaximo;

  bool esCompatibleCon(Mascota mascota) {
    if (!aceptaMascotas) return false;
    if (especiesPermitidas.isNotEmpty &&
        !especiesPermitidas.contains(mascota.especie)) {
      return false;
    }
    if (tamanoMaximo != null && mascota.tamano.orden > tamanoMaximo!.orden) {
      return false;
    }
    return true;
  }

  String get resumenVisible {
    if (!aceptaMascotas) return 'No admite mascotas';
    final especies = especiesPermitidas.isEmpty
        ? 'cualquier especie'
        : especiesPermitidas.map((e) => e.etiqueta.toLowerCase()).join(', ');
    final tamano = tamanoMaximo == null
        ? 'cualquier tamaño'
        : 'hasta ${tamanoMaximo!.etiqueta.toLowerCase()}';
    return 'Acepta $especies ($tamano)';
  }

  factory PoliticaMascotas.desdeJson(Map<String, dynamic> json) {
    final especies = (json['especies_permitidas'] as List<dynamic>? ?? const [])
        .map((e) => EspecieMascota.desdeApi(e.toString()))
        .toList();
    final tamanoCrudo = json['tamano_maximo']?.toString();
    return PoliticaMascotas(
      aceptaMascotas: json['acepta_mascotas'] as bool? ?? false,
      especiesPermitidas: especies,
      tamanoMaximo:
          tamanoCrudo == null ? null : TamanoMascota.desdeApi(tamanoCrudo),
    );
  }

  Map<String, dynamic> aJson() => {
        'acepta_mascotas': aceptaMascotas,
        'especies_permitidas':
            especiesPermitidas.map((e) => e.valorApi).toList(),
        'tamano_maximo': tamanoMaximo?.valorApi,
      };
}

/// Ruta publicada por un Conductor Particular aprobado (`en_curso` o `programada`).
class RutaParticular {
  const RutaParticular({
    required this.id,
    required this.conductorId,
    required this.vehiculoId,
    required this.tipo,
    required this.origenNombre,
    required this.destinoNombre,
    required this.horaSalida,
    required this.geometria,
    this.ubicacionActual,
    required this.precioIndividualCop,
    required this.capacidadTotal,
    required this.cuposDisponibles,
    required this.politicaMascotas,
    required this.estado,
    required this.placaVehiculo,
    required this.tipoVehiculo,
    required this.fotoVehiculoUrl,
    required this.nombreConductor,
    this.fotoConductorUrl,
  });

  final String id;
  final String conductorId;
  final String vehiculoId;
  final TipoRutaParticular tipo;
  final String origenNombre;
  final String destinoNombre;
  final DateTime horaSalida;
  final List<CoordenadaGeo> geometria;
  final CoordenadaGeo? ubicacionActual;
  final int precioIndividualCop;
  final int capacidadTotal;
  final int cuposDisponibles;
  final PoliticaMascotas politicaMascotas;
  final String estado;
  final String placaVehiculo;
  final String tipoVehiculo;
  final String fotoVehiculoUrl;
  final String nombreConductor;
  final String? fotoConductorUrl;

  RutaParticular copiarCon({
    int? cuposDisponibles,
    String? estado,
    TipoRutaParticular? tipo,
  }) {
    return RutaParticular(
      id: id,
      conductorId: conductorId,
      vehiculoId: vehiculoId,
      tipo: tipo ?? this.tipo,
      origenNombre: origenNombre,
      destinoNombre: destinoNombre,
      horaSalida: horaSalida,
      geometria: geometria,
      ubicacionActual: ubicacionActual,
      precioIndividualCop: precioIndividualCop,
      capacidadTotal: capacidadTotal,
      cuposDisponibles: cuposDisponibles ?? this.cuposDisponibles,
      politicaMascotas: politicaMascotas,
      estado: estado ?? this.estado,
      placaVehiculo: placaVehiculo,
      tipoVehiculo: tipoVehiculo,
      fotoVehiculoUrl: fotoVehiculoUrl,
      nombreConductor: nombreConductor,
      fotoConductorUrl: fotoConductorUrl,
    );
  }

  factory RutaParticular.desdeJson(Map<String, dynamic> json) {
    final ubicJson = json['ubicacion_actual'] as Map<String, dynamic>?;
    CoordenadaGeo? ubicacion;
    if (ubicJson != null) {
      final coords = ubicJson['coordinates'] as List<dynamic>?;
      if (coords != null && coords.length >= 2) {
        ubicacion = CoordenadaGeo(
          latitud: (coords[1] as num).toDouble(),
          longitud: (coords[0] as num).toDouble(),
        );
      }
    }
    final salida = json['hora_salida']?.toString();
    return RutaParticular(
      id: json['id']?.toString() ?? '',
      conductorId: json['conductor_id']?.toString() ?? '',
      vehiculoId: json['vehiculo_id']?.toString() ?? '',
      tipo: TipoRutaParticular.desdeApi(json['tipo']?.toString() ?? 'en_curso'),
      origenNombre: json['origen_nombre']?.toString() ?? '',
      destinoNombre: json['destino_nombre']?.toString() ?? '',
      horaSalida: salida == null
          ? DateTime.now()
          : (DateTime.tryParse(salida) ?? DateTime.now()),
      geometria: CoordenadaGeo.listaDesdeGeoJson(
        json['geometria'] as Map<String, dynamic>?,
      ),
      ubicacionActual: ubicacion,
      precioIndividualCop:
          (json['precio_individual_cop'] as num?)?.toInt() ?? 0,
      capacidadTotal: (json['capacidad_total'] as num?)?.toInt() ?? 4,
      cuposDisponibles: (json['cupos_disponibles'] as num?)?.toInt() ?? 0,
      politicaMascotas: PoliticaMascotas.desdeJson(
        (json['politica_mascotas'] as Map<String, dynamic>?) ?? const {},
      ),
      estado: json['estado']?.toString() ?? 'en_curso',
      placaVehiculo: json['placa_vehiculo']?.toString() ?? '',
      tipoVehiculo: json['tipo_vehiculo']?.toString() ?? 'carro',
      fotoVehiculoUrl: json['foto_vehiculo_url']?.toString() ?? '',
      nombreConductor: json['nombre_conductor']?.toString() ?? '',
      fotoConductorUrl: json['foto_conductor_url']?.toString(),
    );
  }
}

/// Ficha de vehículo particular compatible devuelta al pasajero.
class FichaParticularCompatible {
  const FichaParticularCompatible({
    required this.ruta,
    required this.distanciaDestinoMetros,
    this.etaMinutos,
  });

  final RutaParticular ruta;
  final double distanciaDestinoMetros;
  final double? etaMinutos;

  factory FichaParticularCompatible.desdeJson(Map<String, dynamic> json) {
    return FichaParticularCompatible(
      ruta: RutaParticular.desdeJson(
        (json['ruta'] as Map<String, dynamic>?) ?? const {},
      ),
      distanciaDestinoMetros:
          (json['distancia_destino_metros'] as num?)?.toDouble() ?? 0,
      etaMinutos: (json['eta_minutos'] as num?)?.toDouble(),
    );
  }
}

/// Solicitud o reserva de cupos en una ruta particular.
class ReservaParticular {
  const ReservaParticular({
    required this.id,
    required this.rutaId,
    required this.conductorId,
    required this.pasajeroId,
    required this.cantidadPersonas,
    required this.llevaMascota,
    this.mascotaId,
    required this.estado,
    this.notaPasajero,
  });

  final String id;
  final String rutaId;
  final String conductorId;
  final String pasajeroId;
  final int cantidadPersonas;
  final bool llevaMascota;
  final String? mascotaId;
  final EstadoReservaParticular estado;
  final String? notaPasajero;

  ReservaParticular copiarCon({EstadoReservaParticular? estado}) {
    return ReservaParticular(
      id: id,
      rutaId: rutaId,
      conductorId: conductorId,
      pasajeroId: pasajeroId,
      cantidadPersonas: cantidadPersonas,
      llevaMascota: llevaMascota,
      mascotaId: mascotaId,
      estado: estado ?? this.estado,
      notaPasajero: notaPasajero,
    );
  }

  factory ReservaParticular.desdeJson(Map<String, dynamic> json) {
    return ReservaParticular(
      id: json['id']?.toString() ?? '',
      rutaId: json['ruta_id']?.toString() ?? '',
      conductorId: json['conductor_id']?.toString() ?? '',
      pasajeroId: json['pasajero_id']?.toString() ?? '',
      cantidadPersonas: (json['cantidad_personas'] as num?)?.toInt() ?? 1,
      llevaMascota: json['lleva_mascota'] as bool? ?? false,
      mascotaId: json['mascota_id']?.toString(),
      estado: EstadoReservaParticular.desdeApi(
        json['estado']?.toString() ?? 'pendiente',
      ),
      notaPasajero: json['nota_pasajero']?.toString(),
    );
  }
}
