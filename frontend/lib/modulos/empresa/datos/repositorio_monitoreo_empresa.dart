import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../flota_bus/datos/repositorio_flota_bus.dart';
import '../../flota_bus/modelos/modelos_flota_bus.dart';
import '../dominio/geometria_ruta.dart';

/// Lectura del tablero de flota para el mapa en vivo de la Empresa.
///
/// El backend no tiene canal WebSocket para empresas, así que el panel
/// consulta `GET /flota/tablero` cada pocos segundos.
abstract class RepositorioMonitoreoEmpresa {
  /// Cada cuánto el panel vuelve a pedir el tablero.
  static const Duration intervalo = Duration(seconds: 5);

  Future<TableroFlota> obtenerTablero();
}

/// Implementación real: delega en el repositorio de flota compartido.
class RepositorioMonitoreoEmpresaHttp implements RepositorioMonitoreoEmpresa {
  RepositorioMonitoreoEmpresaHttp({required this.flota});

  final RepositorioFlotaBus flota;

  @override
  Future<TableroFlota> obtenerTablero() => flota.obtenerTableroFlota();
}

/// Implementación de demostración: hace avanzar cada bus sobre el trazado
/// vigente de su ruta según su velocidad, para que el mapa se vea en vivo
/// sin conductores reales transmitiendo.
class RepositorioMonitoreoEmpresaSimulado
    implements RepositorioMonitoreoEmpresa {
  RepositorioMonitoreoEmpresaSimulado({
    required this.flota,
    DateTime Function()? reloj,
  }) : _reloj = reloj ?? DateTime.now;

  final RepositorioFlotaBus flota;
  final DateTime Function() _reloj;

  final Map<String, double> _recorrido = {};
  DateTime? _ultimaLectura;

  @override
  Future<TableroFlota> obtenerTablero() async {
    final base = await flota.obtenerTableroFlota();
    final rutas = {for (final r in await flota.listarRutas()) r.id: r};
    final ahora = _reloj();
    final segundos = _ultimaLectura == null
        ? 0.0
        : ahora.difference(_ultimaLectura!).inMilliseconds / 1000;
    _ultimaLectura = ahora;

    final viajes = [
      for (final v in base.viajesActivos)
        _avanzar(v, rutas[v.rutaId], segundos, ahora),
    ];
    return TableroFlota(
      empresaId: base.empresaId,
      totalConductores: base.totalConductores,
      conductoresHabilitados: base.conductoresHabilitados,
      conductoresEnRuta: base.conductoresEnRuta,
      viajesActivos: viajes,
    );
  }

  ViajeBusActivo _avanzar(
    ViajeBusActivo v,
    RutaBus? ruta,
    double segundos,
    DateTime ahora,
  ) {
    final linea = ruta?.geometriaVigente ?? const <CoordenadaGeo>[];
    if (linea.length < 2) return v;
    final largo = GeometriaRuta.longitudMetros(linea);
    if (largo <= 0) return v;

    final previo =
        _recorrido[v.id] ??
        GeometriaRuta.proyectar(
          CoordenadaGeo(latitud: v.latitud, longitud: v.longitud),
          linea,
        );
    // Al llegar al final vuelve a salir desde el origen (servicio circular).
    final actual = (previo + v.velocidadKmh / 3.6 * segundos) % largo;
    _recorrido[v.id] = actual;
    final posicion = GeometriaRuta.puntoA(linea, actual);

    return ViajeBusActivo(
      id: v.id,
      rutaId: v.rutaId,
      empresaId: v.empresaId,
      conductorId: v.conductorId,
      latitud: posicion.punto.latitud,
      longitud: posicion.punto.longitud,
      velocidadKmh: v.velocidadKmh,
      rumboGrados: posicion.rumboGrados,
      estado: v.estado,
      iniciadoEn: v.iniciadoEn,
      finTurnoEn: v.finTurnoEn,
      finalizadoEn: v.finalizadoEn,
      ultimaActualizacion: ahora,
    );
  }
}

/// Proveedor del monitoreo en vivo del panel Empresa.
final proveedorRepositorioMonitoreoEmpresa =
    Provider<RepositorioMonitoreoEmpresa>((ref) {
      final flota = ref.watch(proveedorRepositorioFlotaBus);
      if (ConfiguracionEntorno.usarModoSimulado) {
        return RepositorioMonitoreoEmpresaSimulado(flota: flota);
      }
      return RepositorioMonitoreoEmpresaHttp(flota: flota);
    });
