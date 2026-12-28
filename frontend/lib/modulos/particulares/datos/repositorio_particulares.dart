import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../nucleo/proveedores_nucleo.dart';
import '../../../nucleo/red/cliente_api.dart';
import '../../flota_bus/modelos/modelos_flota_bus.dart';
import '../modelos/modelos_particulares.dart';

/// Puerto de datos para el Módulo 03 (`viajes_particulares`, puerto 8003).
abstract class RepositorioParticulares {
  // === Mascotas ===
  Future<List<Mascota>> listarMisMascotas();
  Future<Mascota> registrarMascota({
    required String nombre,
    required EspecieMascota especie,
    required String raza,
    required TamanoMascota tamano,
    required double pesoKg,
    required FotoCarnetLocal fotoCarnet,
  });

  // === Conductor Particular ===
  Future<List<RutaParticular>> listarMisRutasConductor();
  Future<RutaParticular> publicarRutaParticular({
    required TipoRutaParticular tipo,
    required String origenNombre,
    required String destinoNombre,
    required int precioIndividualCop,
    required int capacidadOfrecida,
    required PoliticaMascotas politicaMascotas,
    required String placaVehiculo,
    required String nombreConductor,
    DateTime? horaSalida,
  });
  Future<List<ReservaParticular>> listarSolicitudesRuta(String rutaId);
  Future<({ReservaParticular reserva, int cuposRestantes})> aceptarReserva(
    String reservaId,
  );
  Future<ReservaParticular> rechazarReserva(String reservaId);
  Future<({ReservaParticular reserva, int cuposRestantes})> registrarDescenso(
    String reservaId,
  );

  // === Pasajero Particular ===
  Future<List<FichaParticularCompatible>> buscarParticulares({
    required String destinoTexto,
    required int cantidadPersonas,
    required bool llevaMascota,
    Mascota? mascota,
  });
  Future<ReservaParticular> solicitarReserva({
    required String rutaId,
    required int cantidadPersonas,
    required bool llevaMascota,
    String? mascotaId,
    String? notaPasajero,
  });
  Future<List<ReservaParticular>> listarMisReservasPasajero();
  Future<ReservaParticular> cancelarReserva(String reservaId);
}

/// Adaptador HTTP conectado al microservicio `viajes_particulares` (puerto 8003).
class RepositorioParticularesHttp implements RepositorioParticulares {
  RepositorioParticularesHttp({required this.clienteApi});

  final ClienteApi clienteApi;

  @override
  Future<List<Mascota>> listarMisMascotas() async {
    final respuesta = await clienteApi.obtener('/mascotas');
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(Mascota.desdeJson)
        .toList();
  }

  @override
  Future<Mascota> registrarMascota({
    required String nombre,
    required EspecieMascota especie,
    required String raza,
    required TamanoMascota tamano,
    required double pesoKg,
    required FotoCarnetLocal fotoCarnet,
  }) async {
    final respuesta = await clienteApi.enviarMultipart(
      '/mascotas',
      campos: {
        'nombre': nombre.trim(),
        'especie': especie.valorApi,
        'raza': raza.trim(),
        'tamano': tamano.valorApi,
        'peso_kg': pesoKg.toString(),
      },
      archivos: {
        'carnet_vacunas': (
          nombreArchivo: fotoCarnet.nombreArchivo,
          bytes: fotoCarnet.bytes,
        ),
      },
    );
    return Mascota.desdeJson(respuesta);
  }

  @override
  Future<List<RutaParticular>> listarMisRutasConductor() async {
    final respuesta = await clienteApi.obtener('/particulares/rutas/mias');
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(RutaParticular.desdeJson)
        .toList();
  }

  @override
  Future<RutaParticular> publicarRutaParticular({
    required TipoRutaParticular tipo,
    required String origenNombre,
    required String destinoNombre,
    required int precioIndividualCop,
    required int capacidadOfrecida,
    required PoliticaMascotas politicaMascotas,
    required String placaVehiculo,
    required String nombreConductor,
    DateTime? horaSalida,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/particulares/rutas',
      cuerpo: {
        'vehiculo_id': 'veh-principal',
        'tipo': tipo.valorApi,
        'origen_nombre': origenNombre.trim(),
        'destino_nombre': destinoNombre.trim(),
        'coordenadas': const [
          {'latitud': 3.4516, 'longitud': -76.5320},
          {'latitud': 3.3750, 'longitud': -76.5330},
        ],
        'precio_individual_cop': precioIndividualCop,
        'capacidad_ofrecida': capacidadOfrecida,
        'politica_mascotas': politicaMascotas.aJson(),
        if (horaSalida != null) 'hora_salida': horaSalida.toIso8601String(),
      },
    );
    return RutaParticular.desdeJson(respuesta);
  }

  @override
  Future<List<ReservaParticular>> listarSolicitudesRuta(String rutaId) async {
    final respuesta = await clienteApi.obtener('/particulares/reservas/ruta/$rutaId');
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(ReservaParticular.desdeJson)
        .toList();
  }

  @override
  Future<({ReservaParticular reserva, int cuposRestantes})> aceptarReserva(
    String reservaId,
  ) async {
    final respuesta = await clienteApi.enviarPost(
      '/particulares/reservas/$reservaId/aceptar',
    );
    return (
      reserva: ReservaParticular.desdeJson(
        (respuesta['reserva'] as Map<String, dynamic>?) ?? const {},
      ),
      cuposRestantes: (respuesta['cupos_disponibles_ruta'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<ReservaParticular> rechazarReserva(String reservaId) async {
    final respuesta = await clienteApi.enviarPost(
      '/particulares/reservas/$reservaId/rechazar',
    );
    return ReservaParticular.desdeJson(
      (respuesta['reserva'] as Map<String, dynamic>?) ?? respuesta,
    );
  }

  @override
  Future<({ReservaParticular reserva, int cuposRestantes})> registrarDescenso(
    String reservaId,
  ) async {
    final respuesta = await clienteApi.enviarPost(
      '/particulares/reservas/$reservaId/descenso',
    );
    return (
      reserva: ReservaParticular.desdeJson(
        (respuesta['reserva'] as Map<String, dynamic>?) ?? const {},
      ),
      cuposRestantes: (respuesta['cupos_disponibles_ruta'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<List<FichaParticularCompatible>> buscarParticulares({
    required String destinoTexto,
    required int cantidadPersonas,
    required bool llevaMascota,
    Mascota? mascota,
  }) async {
    final queryMascota = llevaMascota && mascota != null
        ? '&lleva_mascota=true&mascota_id=${mascota.id}'
        : '&lleva_mascota=false';
    final respuesta = await clienteApi.obtener(
      '/particulares/rutas/buscar?lat_destino=3.375&lon_destino=-76.533&cantidad_personas=$cantidadPersonas$queryMascota',
    );
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(FichaParticularCompatible.desdeJson)
        .toList();
  }

  @override
  Future<ReservaParticular> solicitarReserva({
    required String rutaId,
    required int cantidadPersonas,
    required bool llevaMascota,
    String? mascotaId,
    String? notaPasajero,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/particulares/reservas',
      cuerpo: {
        'ruta_id': rutaId,
        'cantidad_personas': cantidadPersonas,
        'lleva_mascota': llevaMascota,
        'mascota_id': ?mascotaId,
        if (notaPasajero != null && notaPasajero.trim().isNotEmpty)
          'nota_pasajero': notaPasajero.trim(),
      },
    );
    return ReservaParticular.desdeJson(respuesta);
  }

  @override
  Future<List<ReservaParticular>> listarMisReservasPasajero() async {
    final respuesta = await clienteApi.obtener('/particulares/reservas/mias');
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(ReservaParticular.desdeJson)
        .toList();
  }

  @override
  Future<ReservaParticular> cancelarReserva(String reservaId) async {
    final respuesta = await clienteApi.enviarPost(
      '/particulares/reservas/$reservaId/cancelar',
    );
    return ReservaParticular.desdeJson(
      (respuesta['reserva'] as Map<String, dynamic>?) ?? respuesta,
    );
  }
}

/// Adaptador simulado en memoria con control atómico de cupos, filtro de política
/// de mascotas y rutas en curso + programadas.
class RepositorioParticularesSimulado implements RepositorioParticulares {
  RepositorioParticularesSimulado({
    this.retardoSimulado = const Duration(milliseconds: 160),
  }) {
    _sembrar();
  }

  final Duration retardoSimulado;
  final List<Mascota> _mascotas = [];
  final List<RutaParticular> _rutas = [];
  final List<ReservaParticular> _reservas = [];
  int _secuencia = 300;

  void _sembrar() {
    final ahora = DateTime.now();
    _rutas.addAll([
      RutaParticular(
        id: 'part-ruta-01',
        conductorId: 'usr-pasajero-01',
        vehiculoId: 'veh-01',
        tipo: TipoRutaParticular.enCurso,
        origenNombre: 'Chipichape',
        destinoNombre: 'Universidades',
        horaSalida: ahora,
        geometria: const [
          CoordenadaGeo(latitud: 3.4760, longitud: -76.5280),
          CoordenadaGeo(latitud: 3.4350, longitud: -76.5340),
          CoordenadaGeo(latitud: 3.3750, longitud: -76.5330),
        ],
        ubicacionActual: const CoordenadaGeo(latitud: 3.4420, longitud: -76.5330),
        precioIndividualCop: 6500,
        capacidadTotal: 3,
        cuposDisponibles: 3,
        politicaMascotas: const PoliticaMascotas(
          aceptaMascotas: true,
          especiesPermitidas: [EspecieMascota.perro, EspecieMascota.gato],
          tamanoMaximo: TamanoMascota.mediano,
        ),
        estado: 'en_curso',
        placaVehiculo: 'KLM456',
        tipoVehiculo: 'carro',
        fotoVehiculoUrl: 'local://vehiculo_klm456.jpg',
        nombreConductor: 'Camila Pérez',
      ),
      RutaParticular(
        id: 'part-ruta-02',
        conductorId: 'usr-cond-02',
        vehiculoId: 'veh-02',
        tipo: TipoRutaParticular.programada,
        origenNombre: 'Jardín Plaza',
        destinoNombre: 'Aeropuerto Palmira',
        horaSalida: ahora.add(const Duration(hours: 2)),
        geometria: const [
          CoordenadaGeo(latitud: 3.3680, longitud: -76.5280),
          CoordenadaGeo(latitud: 3.4500, longitud: -76.4800),
          CoordenadaGeo(latitud: 3.5430, longitud: -76.3816),
        ],
        precioIndividualCop: 14000,
        capacidadTotal: 4,
        cuposDisponibles: 2,
        politicaMascotas: const PoliticaMascotas(aceptaMascotas: false),
        estado: 'programada',
        placaVehiculo: 'XYZ789',
        tipoVehiculo: 'camioneta',
        fotoVehiculoUrl: 'local://vehiculo_xyz789.jpg',
        nombreConductor: 'Andrés Salgado',
      ),
    ]);

    _reservas.add(
      const ReservaParticular(
        id: 'res-201',
        rutaId: 'part-ruta-01',
        conductorId: 'usr-pasajero-01',
        pasajeroId: 'usr-mateo-rios',
        cantidadPersonas: 2,
        llevaMascota: false,
        estado: EstadoReservaParticular.pendiente,
        notaPasajero: 'Espero frente a la estación Torre de Cali.',
      ),
    );
  }

  Future<void> _esperar() async {
    if (retardoSimulado > Duration.zero) {
      await Future<void>.delayed(retardoSimulado);
    }
  }

  @override
  Future<List<Mascota>> listarMisMascotas() async {
    await _esperar();
    return List.unmodifiable(_mascotas);
  }

  @override
  Future<Mascota> registrarMascota({
    required String nombre,
    required EspecieMascota especie,
    required String raza,
    required TamanoMascota tamano,
    required double pesoKg,
    required FotoCarnetLocal fotoCarnet,
  }) async {
    await _esperar();
    if (fotoCarnet.bytes.isEmpty) {
      throw const ExcepcionApi(
        mensaje: 'La fotografía del carnet de vacunas es obligatoria.',
        codigoEstado: 400,
      );
    }
    _secuencia += 1;
    final mascota = Mascota(
      id: 'mas-$_secuencia',
      usuarioId: 'usr-actual',
      nombre: nombre.trim(),
      especie: especie,
      raza: raza.trim(),
      tamano: tamano,
      pesoKg: pesoKg,
      urlCarnetVacunas: 'local://carnets/${fotoCarnet.nombreArchivo}',
    );
    _mascotas.insert(0, mascota);
    return mascota;
  }

  @override
  Future<List<RutaParticular>> listarMisRutasConductor() async {
    await _esperar();
    return List.unmodifiable(_rutas);
  }

  @override
  Future<RutaParticular> publicarRutaParticular({
    required TipoRutaParticular tipo,
    required String origenNombre,
    required String destinoNombre,
    required int precioIndividualCop,
    required int capacidadOfrecida,
    required PoliticaMascotas politicaMascotas,
    required String placaVehiculo,
    required String nombreConductor,
    DateTime? horaSalida,
  }) async {
    await _esperar();
    _secuencia += 1;
    final nueva = RutaParticular(
      id: 'part-ruta-$_secuencia',
      conductorId: 'usr-pasajero-01',
      vehiculoId: 'veh-01',
      tipo: tipo,
      origenNombre: origenNombre.trim(),
      destinoNombre: destinoNombre.trim(),
      horaSalida: horaSalida ?? DateTime.now().add(const Duration(hours: 1)),
      geometria: const [
        CoordenadaGeo(latitud: 3.4516, longitud: -76.5320),
        CoordenadaGeo(latitud: 3.3750, longitud: -76.5330),
      ],
      ubicacionActual: tipo == TipoRutaParticular.enCurso
          ? const CoordenadaGeo(latitud: 3.4516, longitud: -76.5320)
          : null,
      precioIndividualCop: precioIndividualCop,
      capacidadTotal: capacidadOfrecida,
      cuposDisponibles: capacidadOfrecida,
      politicaMascotas: politicaMascotas,
      estado: tipo.valorApi,
      placaVehiculo: placaVehiculo.trim().toUpperCase(),
      tipoVehiculo: 'carro',
      fotoVehiculoUrl: 'local://vehiculo.jpg',
      nombreConductor: nombreConductor,
    );
    _rutas.insert(0, nueva);
    return nueva;
  }

  @override
  Future<List<ReservaParticular>> listarSolicitudesRuta(String rutaId) async {
    await _esperar();
    return _reservas.where((r) => r.rutaId == rutaId).toList();
  }

  @override
  Future<({ReservaParticular reserva, int cuposRestantes})> aceptarReserva(
    String reservaId,
  ) async {
    await _esperar();
    final idxRes = _reservas.indexWhere((r) => r.id == reservaId);
    if (idxRes == -1) {
      throw const ExcepcionApi(
        mensaje: 'No encontramos la solicitud de reserva.',
        codigoEstado: 404,
      );
    }
    final reserva = _reservas[idxRes];
    final idxRuta = _rutas.indexWhere((r) => r.id == reserva.rutaId);
    final ruta = _rutas[idxRuta];

    if (ruta.cuposDisponibles < reserva.cantidadPersonas) {
      throw const ExcepcionApi(
        mensaje:
            'No hay cupos suficientes disponibles para aceptar esta solicitud.',
        codigoEstado: 409,
        codigoInterno: 'CUPOS_INSUFICIENTES',
      );
    }

    final nuevosCupos = ruta.cuposDisponibles - reserva.cantidadPersonas;
    _rutas[idxRuta] = ruta.copiarCon(cuposDisponibles: nuevosCupos);
    final actualizada =
        reserva.copiarCon(estado: EstadoReservaParticular.aceptada);
    _reservas[idxRes] = actualizada;
    return (reserva: actualizada, cuposRestantes: nuevosCupos);
  }

  @override
  Future<ReservaParticular> rechazarReserva(String reservaId) async {
    await _esperar();
    final idx = _reservas.indexWhere((r) => r.id == reservaId);
    final actualizada =
        _reservas[idx].copiarCon(estado: EstadoReservaParticular.rechazada);
    _reservas[idx] = actualizada;
    return actualizada;
  }

  @override
  Future<({ReservaParticular reserva, int cuposRestantes})> registrarDescenso(
    String reservaId,
  ) async {
    await _esperar();
    final idxRes = _reservas.indexWhere((r) => r.id == reservaId);
    final reserva = _reservas[idxRes];
    final idxRuta = _rutas.indexWhere((r) => r.id == reserva.rutaId);
    final ruta = _rutas[idxRuta];

    final nuevosCupos = (ruta.cuposDisponibles + reserva.cantidadPersonas)
        .clamp(0, ruta.capacidadTotal);
    _rutas[idxRuta] = ruta.copiarCon(cuposDisponibles: nuevosCupos);
    final actualizada =
        reserva.copiarCon(estado: EstadoReservaParticular.completada);
    _reservas[idxRes] = actualizada;
    return (reserva: actualizada, cuposRestantes: nuevosCupos);
  }

  @override
  Future<List<FichaParticularCompatible>> buscarParticulares({
    required String destinoTexto,
    required int cantidadPersonas,
    required bool llevaMascota,
    Mascota? mascota,
  }) async {
    await _esperar();
    final filtro = destinoTexto.trim().toLowerCase();
    final compatibles = <FichaParticularCompatible>[];

    for (final ruta in _rutas) {
      if (ruta.cuposDisponibles < cantidadPersonas) continue;
      if (filtro.isNotEmpty) {
        final coincide = ruta.destinoNombre.toLowerCase().contains(filtro) ||
            ruta.origenNombre.toLowerCase().contains(filtro);
        if (!coincide) continue;
      }
      if (llevaMascota) {
        if (mascota == null || !ruta.politicaMascotas.esCompatibleCon(mascota)) {
          continue;
        }
      }
      compatibles.add(
        FichaParticularCompatible(
          ruta: ruta,
          distanciaDestinoMetros: 320,
          etaMinutos: ruta.tipo == TipoRutaParticular.enCurso ? 6.0 : null,
        ),
      );
    }
    return compatibles;
  }

  @override
  Future<ReservaParticular> solicitarReserva({
    required String rutaId,
    required int cantidadPersonas,
    required bool llevaMascota,
    String? mascotaId,
    String? notaPasajero,
  }) async {
    await _esperar();
    if (llevaMascota && (mascotaId == null || mascotaId.isEmpty)) {
      throw const ExcepcionApi(
        mensaje: 'Registra una mascota con carnet de vacunas antes de solicitar.',
        codigoEstado: 400,
      );
    }
    _secuencia += 1;
    final nueva = ReservaParticular(
      id: 'res-$_secuencia',
      rutaId: rutaId,
      conductorId: 'usr-pasajero-01',
      pasajeroId: 'usr-actual',
      cantidadPersonas: cantidadPersonas,
      llevaMascota: llevaMascota,
      mascotaId: mascotaId,
      estado: EstadoReservaParticular.pendiente,
      notaPasajero: notaPasajero,
    );
    _reservas.insert(0, nueva);
    return nueva;
  }

  @override
  Future<List<ReservaParticular>> listarMisReservasPasajero() async {
    await _esperar();
    return _reservas.where((r) => r.pasajeroId == 'usr-actual').toList();
  }

  @override
  Future<ReservaParticular> cancelarReserva(String reservaId) async {
    await _esperar();
    final idxRes = _reservas.indexWhere((r) => r.id == reservaId);
    final reserva = _reservas[idxRes];
    if (reserva.estado == EstadoReservaParticular.aceptada) {
      final idxRuta = _rutas.indexWhere((r) => r.id == reserva.rutaId);
      if (idxRuta != -1) {
        final ruta = _rutas[idxRuta];
        final nuevosCupos = (ruta.cuposDisponibles + reserva.cantidadPersonas)
            .clamp(0, ruta.capacidadTotal);
        _rutas[idxRuta] = ruta.copiarCon(cuposDisponibles: nuevosCupos);
      }
    }
    final actualizada =
        reserva.copiarCon(estado: EstadoReservaParticular.cancelada);
    _reservas[idxRes] = actualizada;
    return actualizada;
  }
}

/// Proveedor del cliente HTTP dedicado al microservicio `viajes_particulares` (8003).
final proveedorClienteApiParticulares = Provider<ClienteApi>((ref) {
  final almacen = ref.watch(proveedorAlmacenSesion);
  final cliente = ClienteApi(
    urlBase: ConfiguracionEntorno.urlApiParticulares,
    obtenerTokenAcceso: () => almacen.tokenAcceso,
    renovarSesion: ref.watch(proveedorRenovadorSesion).renovar,
  );
  ref.onDispose(cliente.cerrar);
  return cliente;
});

/// Proveedor del repositorio de viajes particulares y mascotas.
final proveedorRepositorioParticulares = Provider<RepositorioParticulares>((ref) {
  if (ConfiguracionEntorno.usarModoSimulado) {
    return RepositorioParticularesSimulado();
  }
  return RepositorioParticularesHttp(
    clienteApi: ref.watch(proveedorClienteApiParticulares),
  );
});
