import 'dart:math' as math;

import '../../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../../estado/progreso_paradas.dart';

/// Todo lo que el mapa de la cabina dibuja en un momento dado.
class DatosMapaCabina {
  DatosMapaCabina({
    required this.trazado,
    required this.paradas,
    required this.posicionBus,
    required this.rumboGrados,
  }) : recorrido = RecorridoPartido.calcular(
         trazado: trazado,
         posicionBus: posicionBus,
       ),
       progreso = ProgresoParadas.calcular(
         paradas: paradas,
         trazado: trazado,
         posicionBus: posicionBus,
       );

  final List<CoordenadaGeo> trazado;

  /// Paradas ordenadas; vacía si la ruta no usa paradas.
  final List<ParadaBus> paradas;
  final CoordenadaGeo posicionBus;
  final double rumboGrados;
  final RecorridoPartido recorrido;
  final ProgresoParadas progreso;

  ParadaBus? get proximaParada {
    final indice = progreso.indiceProxima;
    return indice == null ? null : paradas[indice];
  }

  /// Texto como `Torre de Cali · a 4,6 km`; `null` si no hay próxima parada.
  String? get textoProximaParada {
    final parada = proximaParada;
    if (parada == null) return null;
    final metros = metrosPorRecorrer(
      trazado: trazado,
      posicionBus: posicionBus,
      destino: CoordenadaGeo(
        latitud: parada.latitud,
        longitud: parada.longitud,
      ),
    );
    return '${parada.nombre} · a ${formatearDistancia(metros)}';
  }

  /// Puntos que deben caber al ver la ruta completa.
  List<CoordenadaGeo> get puntosVisibles => [
    posicionBus,
    ...trazado,
    for (final p in paradas)
      CoordenadaGeo(latitud: p.latitud, longitud: p.longitud),
  ];

  /// Margen alrededor de la ruta, por si hay que tomar un desvío (unos 3 km).
  static const double _margenZona = 0.027;

  /// Zona por la que se puede mover el mapa: la ruta y sus alrededores. Al
  /// conductor no le sirve ver otras ciudades. Solo crece si el bus se sale.
  ZonaMapa get zonaRuta {
    final base = trazado.isEmpty && paradas.isEmpty
        ? [posicionBus]
        : [
            ...trazado,
            for (final p in paradas)
              CoordenadaGeo(latitud: p.latitud, longitud: p.longitud),
          ];
    final lats = base.map((p) => p.latitud);
    final lons = base.map((p) => p.longitud);
    return ZonaMapa(
      sur: math.min(lats.reduce(math.min) - _margenZona, posicionBus.latitud),
      norte: math.max(lats.reduce(math.max) + _margenZona, posicionBus.latitud),
      oeste: math.min(
        lons.reduce(math.min) - _margenZona,
        posicionBus.longitud,
      ),
      este: math.max(lons.reduce(math.max) + _margenZona, posicionBus.longitud),
    );
  }

  static String formatearDistancia(double metros) {
    if (metros < 1000) return '${(metros / 10).round() * 10} m';
    return '${(metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
  }
}

/// Rectángulo del mapa en coordenadas.
class ZonaMapa {
  const ZonaMapa({
    required this.sur,
    required this.norte,
    required this.oeste,
    required this.este,
  });

  final double sur;
  final double norte;
  final double oeste;
  final double este;

  /// Lo más lejos que se puede alejar el mapa: lo justo para ver la zona
  /// completa incluso en el mapa sin ampliar.
  double get zoomMinimo {
    final extension = math.max(norte - sur, este - oeste);
    return (math.log(360 / extension) / math.ln2 - 2.3).clamp(5.0, 13.0);
  }
}
