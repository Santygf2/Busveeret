import '../../flota_bus/modelos/modelos_flota_bus.dart';
import 'geometria_ruta.dart';

/// Un bus ubicado sobre el recorrido de su ruta.
class BusEnPulso {
  const BusEnPulso({
    required this.viaje,
    required this.metros,
    required this.avance,
    required this.deVuelta,
    required this.sinSenal,
    required this.fueraDeRuta,
  });

  final ViajeBusActivo viaje;

  /// Metros desde el origen de la ruta.
  final double metros;

  /// De 0 (origen) a 1 (destino).
  final double avance;

  /// Va hacia el origen, según su rumbo.
  final bool deVuelta;
  final bool sinSenal;
  final bool fueraDeRuta;
}

/// Dos buses de la misma ruta y sentido, demasiado juntos.
typedef BusesPegados = ({BusEnPulso atras, BusEnPulso adelante, double metros});

/// Lectura operativa de una ruta en este momento: dónde va cada bus, cuáles
/// van pegados y cuáles se alejaron del recorrido.
class PulsoRuta {
  const PulsoRuta._({
    required this.ruta,
    required this.buses,
    required this.paradas,
    required this.pegados,
    required this.mayorSeparacion,
  });

  /// A menos de esto, dos buses prestan el servicio de uno solo.
  static const double metrosPegados = 400;

  /// En las terminales es normal que los buses estén juntos.
  static const double metrosTerminal = 200;

  /// Margen amplio: el trazado se dibuja a mano con pocos puntos.
  static const double metrosFueraDeRuta = 500;

  final RutaBus ruta;
  final List<BusEnPulso> buses;

  /// Avance de cada parada, de 0 a 1.
  final List<double> paradas;
  final List<BusesPegados> pegados;

  /// Mayor distancia entre dos buses seguidos del mismo sentido.
  final double? mayorSeparacion;

  Iterable<BusEnPulso> get fueraDeRuta => buses.where((b) => b.fueraDeRuta);
  bool get requiereAtencion => pegados.isNotEmpty || fueraDeRuta.isNotEmpty;

  /// `null` si la ruta no tiene un trazado utilizable.
  static PulsoRuta? leer(
    RutaBus ruta,
    List<ViajeBusActivo> viajes, {
    required bool Function(ViajeBusActivo viaje) sinSenal,
  }) {
    final linea = ruta.geometriaVigente.length >= 2
        ? ruta.geometriaVigente
        : ruta.geometria;
    final largo = GeometriaRuta.longitudMetros(linea);
    if (largo <= 0) return null;

    final buses = [
      for (final viaje in viajes) _ubicar(viaje, linea, largo, sinSenal(viaje)),
    ]..sort((a, b) => a.metros.compareTo(b.metros));

    final pegados = <BusesPegados>[];
    double? mayor;
    for (final deVuelta in [false, true]) {
      final fila = [
        for (final b in buses)
          if (b.deVuelta == deVuelta && !b.sinSenal && !b.fueraDeRuta) b,
      ];
      for (var i = 1; i < fila.length; i++) {
        final (a, b) = (fila[i - 1], fila[i]);
        final metros = b.metros - a.metros;
        if (mayor == null || metros > mayor) mayor = metros;
        final enTerminal =
            b.metros < metrosTerminal || a.metros > largo - metrosTerminal;
        if (metros < metrosPegados && !enTerminal) {
          pegados.add((
            atras: deVuelta ? b : a,
            adelante: deVuelta ? a : b,
            metros: metros,
          ));
        }
      }
    }

    return PulsoRuta._(
      ruta: ruta,
      buses: buses,
      paradas: [
        if (ruta.usaParadas)
          for (final p in ruta.paradas)
            GeometriaRuta.proyectar(
                  CoordenadaGeo(latitud: p.latitud, longitud: p.longitud),
                  linea,
                ) /
                largo,
      ],
      pegados: pegados,
      mayorSeparacion: mayor,
    );
  }

  static BusEnPulso _ubicar(
    ViajeBusActivo viaje,
    List<CoordenadaGeo> linea,
    double largo,
    bool sinSenal,
  ) {
    final posicion = CoordenadaGeo(
      latitud: viaje.latitud,
      longitud: viaje.longitud,
    );
    final metros = GeometriaRuta.proyectar(posicion, linea);
    final enRuta = GeometriaRuta.puntoA(linea, metros);
    return BusEnPulso(
      viaje: viaje,
      metros: metros,
      avance: (metros / largo).clamp(0.0, 1.0),
      deVuelta: GeometriaRuta.vaDeVuelta(posicion, viaje.rumboGrados, linea),
      sinSenal: sinSenal,
      fueraDeRuta:
          !sinSenal &&
          GeometriaRuta.metrosEntre(posicion, enRuta.punto) > metrosFueraDeRuta,
    );
  }

  /// Rutas con buses en la calle; primero las que requieren atención.
  static List<PulsoRuta> deLaFlota(
    List<RutaBus> rutas,
    List<ViajeBusActivo> viajes, {
    required bool Function(ViajeBusActivo viaje) sinSenal,
  }) {
    final porRuta = <String, List<ViajeBusActivo>>{};
    for (final v in viajes) {
      (porRuta[v.rutaId] ??= []).add(v);
    }
    final pulsos = [
      for (final ruta in rutas)
        if (porRuta[ruta.id] case final suyos?)
          ?leer(ruta, suyos, sinSenal: sinSenal),
    ];
    return [
      ...pulsos.where((p) => p.requiereAtencion),
      ...pulsos.where((p) => !p.requiereAtencion),
    ];
  }
}
