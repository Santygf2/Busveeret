import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../flota_bus/modelos/modelos_flota_bus.dart';

/// Qué muestra la cámara del mapa.
enum VistaMapaCabina {
  /// Detrás del bus, inclinada y girada hacia donde va, como un navegador.
  conduccion,

  /// Desde arriba, cerca del bus y con el norte hacia arriba.
  desdeArriba,

  /// Toda la ruta a la vez.
  rutaCompleta,

  /// Donde la dejó el conductor al mover el mapa con el dedo.
  libre;

  bool get sigueAlBus => this == conduccion || this == desdeArriba;
}

/// Posición de la cámara sobre el mapa.
class CamaraCabina {
  const CamaraCabina({
    required this.centro,
    required this.zoom,
    this.inclinacion = 0,
    this.giro = 0,
  });

  static const double inclinacionConduccion = 50;
  static const double _zoomConduccion = 16.4;
  static const double _zoomDesdeArriba = 14.6;

  final CoordenadaGeo centro;
  final double zoom;

  /// Grados desde la vertical: 0 es ver desde arriba.
  final double inclinacion;

  /// Rumbo que queda hacia la parte de arriba de la pantalla.
  final double giro;

  factory CamaraCabina.desdeArriba(CoordenadaGeo posicionBus) =>
      CamaraCabina(centro: posicionBus, zoom: _zoomDesdeArriba);

  /// Mira hacia adelante: el centro queda delante del bus para ver más calle
  /// por recorrer que la que ya pasó.
  factory CamaraCabina.conduccion({
    required CoordenadaGeo posicionBus,
    required double rumboGrados,
    required double alto,
  }) {
    final rumbo = rumboGrados * math.pi / 180;
    final cosLat = math.cos(posicionBus.latitud * math.pi / 180);
    // Metros que mide un punto de pantalla con este zoom.
    final metrosPorPunto =
        40075017 * cosLat / (_puntosMundo * math.pow(2, _zoomConduccion));
    final adelanto = alto * 0.22 * metrosPorPunto;
    return CamaraCabina(
      centro: CoordenadaGeo(
        latitud: posicionBus.latitud + adelanto * math.cos(rumbo) / 110574,
        longitud:
            posicionBus.longitud +
            adelanto * math.sin(rumbo) / (111320 * cosLat),
      ),
      zoom: _zoomConduccion,
      inclinacion: inclinacionConduccion,
      giro: rumboGrados % 360,
    );
  }

  /// Encaja todos los [puntos] en un mapa de [tamano], dejando [margen] libre
  /// para los letreros y botones.
  factory CamaraCabina.rutaCompleta({
    required List<CoordenadaGeo> puntos,
    required Size tamano,
    required EdgeInsets margen,
  }) {
    final xs = puntos.map((p) => _x(p.longitud));
    final ys = puntos.map((p) => _y(p.latitud));
    final minX = xs.reduce(math.min);
    final maxX = xs.reduce(math.max);
    final minY = ys.reduce(math.min);
    final maxY = ys.reduce(math.max);
    final util = margen.deflateRect(Offset.zero & tamano);
    const minimo = 1e-6;
    final escala = math.min(
      math.max(util.width, 40) / math.max(maxX - minX, minimo),
      math.max(util.height, 40) / math.max(maxY - minY, minimo),
    );
    final zoom = math.min(
      math.log(escala / _puntosMundo) / math.ln2,
      _zoomDesdeArriba,
    );
    final escalaFinal = _puntosMundo * math.pow(2, zoom);
    // Corre el centro para que la ruta quede en la parte libre.
    final corrimiento = util.center - tamano.center(Offset.zero);
    return CamaraCabina(
      centro: CoordenadaGeo(
        latitud: _latitud((minY + maxY) / 2 - corrimiento.dy / escalaFinal),
        longitud:
            ((minX + maxX) / 2 - corrimiento.dx / escalaFinal) * 360 - 180,
      ),
      zoom: zoom,
    );
  }

  /// Ancho del mundo entero, en puntos de pantalla, con zoom 0.
  static const double _puntosMundo = 512;

  // Proyección Mercator, con el mundo de 0 a 1 en cada eje.
  static double _x(double longitud) => (longitud + 180) / 360;

  static double _y(double latitud) {
    final rad = latitud * math.pi / 180;
    return (1 - math.log(math.tan(rad) + 1 / math.cos(rad)) / math.pi) / 2;
  }

  static double _latitud(double y) {
    final n = math.pi * (1 - 2 * y);
    return math.atan((math.exp(n) - math.exp(-n)) / 2) * 180 / math.pi;
  }
}
