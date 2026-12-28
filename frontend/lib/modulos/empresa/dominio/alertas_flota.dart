import '../../flota_bus/modelos/modelos_flota_bus.dart';
import 'pulso_ruta.dart';

/// Motivo por el que un bus en ruta merece atención.
enum AlertaBus { sinSenal, fueraDeRuta, pegado, turnoVencido }

/// Buses que requieren atención en este momento.
abstract final class AlertasFlota {
  /// Alertas por id de viaje. Los buses sin alertas no aparecen.
  static Map<String, Set<AlertaBus>> leer({
    required List<RutaBus> rutas,
    required List<ViajeBusActivo> viajes,
    required DateTime ahora,
    required bool Function(ViajeBusActivo viaje) sinSenal,
  }) {
    final alertas = <String, Set<AlertaBus>>{};
    void anotar(ViajeBusActivo v, AlertaBus a) => (alertas[v.id] ??= {}).add(a);

    for (final v in viajes) {
      if (sinSenal(v)) anotar(v, AlertaBus.sinSenal);
      if (v.finTurnoEn.isBefore(ahora)) anotar(v, AlertaBus.turnoVencido);
    }
    for (final pulso in PulsoRuta.deLaFlota(
      rutas,
      viajes,
      sinSenal: sinSenal,
    )) {
      for (final b in pulso.fueraDeRuta) {
        anotar(b.viaje, AlertaBus.fueraDeRuta);
      }
      for (final p in pulso.pegados) {
        anotar(p.atras.viaje, AlertaBus.pegado);
        anotar(p.adelante.viaje, AlertaBus.pegado);
      }
    }
    return alertas;
  }
}
