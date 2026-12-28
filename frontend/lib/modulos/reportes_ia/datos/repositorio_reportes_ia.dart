import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../nucleo/proveedores_nucleo.dart';
import '../../../nucleo/red/cliente_api.dart';
import '../modelos/modelos_reportes_ia.dart';

/// Puerto de datos para el Módulo 04 (`reportes_chat_ia`, puerto 8004).
abstract class RepositorioReportesIa {
  Future<ReporteIncidente> reportarAnomaliaConductor({
    required String viajeBusId,
    required String rutaId,
    required TipoIncidenteConductor tipo,
    required double latitud,
    required double longitud,
    String? descripcion,
  });

  Future<ReporteIncidente> reportarIncidentePasajero({
    required String viajeBusId,
    required String rutaId,
    required TipoIncidentePasajero tipo,
    required double latitud,
    required double longitud,
    String? descripcion,
  });

  Future<List<ReporteIncidente>> listarReportesActivosRuta(String rutaId);

  Future<RespuestaConsultaIa> consultarAsistenteTransporte({
    required String mensaje,
    double? latitud,
    double? longitud,
  });
}

/// Adaptador HTTP conectado a `reportes_chat_ia` (puerto 8004).
class RepositorioReportesIaHttp implements RepositorioReportesIa {
  RepositorioReportesIaHttp({required this.clienteApi});

  final ClienteApi clienteApi;

  @override
  Future<ReporteIncidente> reportarAnomaliaConductor({
    required String viajeBusId,
    required String rutaId,
    required TipoIncidenteConductor tipo,
    required double latitud,
    required double longitud,
    String? descripcion,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/reportes/conductor',
      cuerpo: {
        'viaje_bus_id': viajeBusId,
        'ruta_id': rutaId,
        'tipo_incidente': tipo.valorApi,
        'latitud': latitud,
        'longitud': longitud,
        if (descripcion != null && descripcion.trim().isNotEmpty)
          'descripcion': descripcion.trim(),
      },
    );
    return ReporteIncidente.desdeJson(respuesta);
  }

  @override
  Future<ReporteIncidente> reportarIncidentePasajero({
    required String viajeBusId,
    required String rutaId,
    required TipoIncidentePasajero tipo,
    required double latitud,
    required double longitud,
    String? descripcion,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/reportes/pasajero',
      cuerpo: {
        'viaje_bus_id': viajeBusId,
        'ruta_id': rutaId,
        'tipo_incidente': tipo.valorApi,
        'latitud': latitud,
        'longitud': longitud,
        if (descripcion != null && descripcion.trim().isNotEmpty)
          'descripcion': descripcion.trim(),
      },
    );
    return ReporteIncidente.desdeJson(respuesta);
  }

  @override
  Future<List<ReporteIncidente>> listarReportesActivosRuta(
    String rutaId,
  ) async {
    final respuesta = await clienteApi.obtener('/reportes/ruta/$rutaId');
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(ReporteIncidente.desdeJson)
        .toList();
  }

  @override
  Future<RespuestaConsultaIa> consultarAsistenteTransporte({
    required String mensaje,
    double? latitud,
    double? longitud,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/asistente-ia/consultar',
      cuerpo: {
        'mensaje': mensaje.trim(),
        'latitud': ?latitud,
        'longitud': ?longitud,
      },
    );
    return RespuestaConsultaIa.desdeJson(respuesta);
  }
}

/// Adaptador simulado en memoria con publicación inmediata de conductor,
/// validación espacio-temporal (5 min / <= 30 m) y guardrail de Chat IA.
class RepositorioReportesIaSimulado implements RepositorioReportesIa {
  RepositorioReportesIaSimulado({
    this.retardoSimulado = const Duration(milliseconds: 140),
  });

  final Duration retardoSimulado;
  final List<ReporteIncidente> _reportes = [];
  int _secuencia = 400;

  static const _palabrasTransporte = [
    'bus',
    'ruta',
    'parada',
    'estacion',
    'estación',
    'llegar',
    'destino',
    'transporte',
    'pasaje',
    'universidades',
    'menga',
    'centro',
    'terminal',
    'coger',
    'tomar',
    'paradero',
    'viaje',
  ];

  Future<void> _esperar() async {
    if (retardoSimulado > Duration.zero) {
      await Future<void>.delayed(retardoSimulado);
    }
  }

  @override
  Future<ReporteIncidente> reportarAnomaliaConductor({
    required String viajeBusId,
    required String rutaId,
    required TipoIncidenteConductor tipo,
    required double latitud,
    required double longitud,
    String? descripcion,
  }) async {
    await _esperar();
    _secuencia += 1;
    final reporte = ReporteIncidente(
      id: 'rep-$_secuencia',
      viajeBusId: viajeBusId,
      rutaId: rutaId,
      origen: 'conductor_bus',
      tipoIncidente: tipo.valorApi,
      descripcion: descripcion?.trim(),
      latitud: latitud,
      longitud: longitud,
      estado: EstadoReporteIncidente.activo,
      motivoResolucion: 'Publicado de inmediato por el conductor del bus.',
    );
    _reportes.insert(0, reporte);
    return reporte;
  }

  @override
  Future<ReporteIncidente> reportarIncidentePasajero({
    required String viajeBusId,
    required String rutaId,
    required TipoIncidentePasajero tipo,
    required double latitud,
    required double longitud,
    String? descripcion,
  }) async {
    await _esperar();
    _secuencia += 1;
    final reporte = ReporteIncidente(
      id: 'rep-$_secuencia',
      viajeBusId: viajeBusId,
      rutaId: rutaId,
      origen: 'pasajero',
      tipoIncidente: tipo.valorApi,
      descripcion: descripcion?.trim(),
      latitud: latitud,
      longitud: longitud,
      estado: EstadoReporteIncidente.pendienteValidacion,
      motivoResolucion:
          'En validación: se activará si el bus permanece 5 min dentro de un radio de 30 m.',
    );
    _reportes.insert(0, reporte);
    return reporte;
  }

  @override
  Future<List<ReporteIncidente>> listarReportesActivosRuta(
    String rutaId,
  ) async {
    await _esperar();
    return _reportes
        .where(
          (r) =>
              r.rutaId == rutaId &&
              (r.estado == EstadoReporteIncidente.activo ||
                  r.estado == EstadoReporteIncidente.pendienteValidacion),
        )
        .toList();
  }

  @override
  Future<RespuestaConsultaIa> consultarAsistenteTransporte({
    required String mensaje,
    double? latitud,
    double? longitud,
  }) async {
    await _esperar();
    final texto = mensaje.toLowerCase();
    final esTransporte = _palabrasTransporte.any(texto.contains);

    if (!esTransporte) {
      return const RespuestaConsultaIa(
        respuesta:
            'Solo puedo ayudarte con dudas de transporte en Busveeret: rutas de bus, paradas cercanas y cómo llegar a tu destino.',
        esDominioTransporte: false,
        proveedor: 'gemini-guardrail',
        paradasRecomendadas: [],
      );
    }

    return const RespuestaConsultaIa(
      respuesta:
          'Para tu trayecto puedes abordar la Ruta E21 - Norte Sur en la parada Torre de Cali (a 180 m de tu ubicación). También circula la Ruta P10 hacia Meléndez.',
      esDominioTransporte: true,
      proveedor: 'gemini-hexagonal',
      paradasRecomendadas: [
        ParadaRecomendada(
          rutaId: 'ruta-e21',
          nombreRuta: 'Ruta E21 - Norte Sur',
          origen: 'Terminal Menga',
          destino: 'Universidades',
          paradaCercana: 'Torre de Cali',
          distanciaMetros: 180,
        ),
      ],
    );
  }
}

/// Proveedor del cliente HTTP dedicado al microservicio `reportes_chat_ia` (8004).
final proveedorClienteApiReportesIa = Provider<ClienteApi>((ref) {
  final almacen = ref.watch(proveedorAlmacenSesion);
  final cliente = ClienteApi(
    urlBase: ConfiguracionEntorno.urlApiReportesIa,
    obtenerTokenAcceso: () => almacen.tokenAcceso,
    renovarSesion: ref.watch(proveedorRenovadorSesion).renovar,
  );
  ref.onDispose(cliente.cerrar);
  return cliente;
});

/// Proveedor del repositorio de reportes Waze y Chat IA.
final proveedorRepositorioReportesIa = Provider<RepositorioReportesIa>((ref) {
  if (ConfiguracionEntorno.usarModoSimulado) {
    return RepositorioReportesIaSimulado();
  }
  return RepositorioReportesIaHttp(
    clienteApi: ref.watch(proveedorClienteApiReportesIa),
  );
});
