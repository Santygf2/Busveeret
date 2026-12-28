import '../../flota_bus/modelos/modelos_flota_bus.dart';

/// Lo que llega por el canal en vivo de la empresa.
sealed class EventoFlota {
  const EventoFlota();

  /// `null` si el tipo no le interesa al panel o si faltan datos.
  static EventoFlota? desdeJson(Map<String, dynamic> json) {
    switch (json['tipo']) {
      case 'posicion_bus':
        final latitud = json['latitud'];
        final longitud = json['longitud'];
        final viajeId = json['viaje_id'];
        if (latitud is! num || longitud is! num || viajeId is! String) {
          return null;
        }
        final velocidad = json['velocidad_kmh'];
        final rumbo = json['rumbo_grados'];
        return PosicionBus(
          viajeId: viajeId,
          latitud: latitud.toDouble(),
          longitud: longitud.toDouble(),
          velocidadKmh: velocidad is num ? velocidad.toDouble() : 0,
          rumboGrados: rumbo is num ? rumbo.toDouble() : 0,
          momento:
              DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
              DateTime.now(),
        );
      case 'viaje_finalizado':
        final viajeId = json['viaje_id'];
        return viajeId is String ? ViajeFinalizado(viajeId) : null;
      case 'desvio_actualizado':
        return const DesvioActualizado();
      default:
        return null;
    }
  }
}

class CanalAbierto extends EventoFlota {
  const CanalAbierto();
}

class CanalCerrado extends EventoFlota {
  const CanalCerrado();
}

class DesvioActualizado extends EventoFlota {
  const DesvioActualizado();
}

class ViajeFinalizado extends EventoFlota {
  const ViajeFinalizado(this.viajeId);

  final String viajeId;
}

class PosicionBus extends EventoFlota {
  const PosicionBus({
    required this.viajeId,
    required this.latitud,
    required this.longitud,
    required this.velocidadKmh,
    required this.rumboGrados,
    required this.momento,
  });

  final String viajeId;
  final double latitud;
  final double longitud;
  final double velocidadKmh;
  final double rumboGrados;
  final DateTime momento;

  /// Tablero con el bus en su nueva posición, o `null` si ese viaje aún no
  /// está en el tablero (acaba de empezar y hay que volver a pedirlo).
  TableroFlota? aplicarA(TableroFlota tablero) {
    final indice = tablero.viajesActivos.indexWhere((v) => v.id == viajeId);
    if (indice == -1) return null;
    final v = tablero.viajesActivos[indice];
    // Un mensaje atrasado no debe devolver el bus.
    if (momento.isBefore(v.ultimaActualizacion)) return tablero;
    return TableroFlota(
      empresaId: tablero.empresaId,
      totalConductores: tablero.totalConductores,
      conductoresHabilitados: tablero.conductoresHabilitados,
      conductoresEnRuta: tablero.conductoresEnRuta,
      viajesActivos: [
        ...tablero.viajesActivos.take(indice),
        ViajeBusActivo(
          id: v.id,
          rutaId: v.rutaId,
          empresaId: v.empresaId,
          conductorId: v.conductorId,
          latitud: latitud,
          longitud: longitud,
          velocidadKmh: velocidadKmh,
          rumboGrados: rumboGrados,
          estado: v.estado,
          iniciadoEn: v.iniciadoEn,
          finTurnoEn: v.finTurnoEn,
          finalizadoEn: v.finalizadoEn,
          ultimaActualizacion: momento,
        ),
        ...tablero.viajesActivos.skip(indice + 1),
      ],
    );
  }
}
