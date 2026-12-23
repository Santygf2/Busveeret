import 'dart:math' as math;

import '../../flota_bus/modelos/modelos_flota_bus.dart';

/// Metros a los que se considera que el bus está en la parada.
const double radioParadaMetros = 80;

/// Avance del bus sobre las paradas de su ruta.
class ProgresoParadas {
  const ProgresoParadas({this.indiceActual, this.indiceProxima});

  /// Parada en la que está el bus ahora mismo; `null` si va en camino.
  final int? indiceActual;

  /// Siguiente parada del recorrido; `null` si ya no quedan.
  final int? indiceProxima;

  /// `true` si el bus ya dejó atrás la parada [indice].
  bool yaPaso(int indice) {
    if (indice == indiceActual) return false;
    final proxima = indiceProxima;
    return proxima == null || indice < proxima;
  }

  /// Calcula la próxima parada según cuánto lleva recorrido el bus sobre el
  /// trazado, y no por simple cercanía: así una parada que ya pasó no vuelve a
  /// aparecer como la siguiente.
  ///
  /// [paradas] debe venir ordenada por `orden`.
  factory ProgresoParadas.calcular({
    required List<ParadaBus> paradas,
    required List<CoordenadaGeo> trazado,
    required CoordenadaGeo posicionBus,
  }) {
    if (paradas.isEmpty) return const ProgresoParadas();

    final puntosParadas = [
      for (final p in paradas)
        CoordenadaGeo(latitud: p.latitud, longitud: p.longitud),
    ];
    // Sin trazado útil se usa la línea que une las paradas.
    final linea = trazado.length >= 2 ? trazado : puntosParadas;
    final plano = _PlanoLocal(posicionBus.latitud);
    final avanceBus = plano.avanceSobre(linea, posicionBus);

    int? actual;
    var menorDistancia = radioParadaMetros;
    for (var i = 0; i < puntosParadas.length; i++) {
      final distancia = plano.distancia(puntosParadas[i], posicionBus);
      if (distancia <= menorDistancia) {
        menorDistancia = distancia;
        actual = i;
      }
    }
    if (actual != null) {
      final siguiente = actual + 1;
      return ProgresoParadas(
        indiceActual: actual,
        indiceProxima: siguiente < paradas.length ? siguiente : null,
      );
    }

    for (var i = 0; i < puntosParadas.length; i++) {
      if (plano.avanceSobre(linea, puntosParadas[i]) > avanceBus) {
        return ProgresoParadas(indiceProxima: i);
      }
    }
    return const ProgresoParadas();
  }
}

/// Trazado de la ruta partido en la posición del bus.
class RecorridoPartido {
  const RecorridoPartido({required this.hecho, required this.pendiente});

  final List<CoordenadaGeo> hecho;
  final List<CoordenadaGeo> pendiente;

  /// Separa lo que el bus ya recorrió de [trazado] y lo que le falta.
  factory RecorridoPartido.calcular({
    required List<CoordenadaGeo> trazado,
    required CoordenadaGeo posicionBus,
  }) {
    if (trazado.length < 2) {
      return RecorridoPartido(hecho: const [], pendiente: trazado);
    }
    final plano = _PlanoLocal(posicionBus.latitud);
    final avance = plano.avanceSobre(trazado, posicionBus);
    var recorrido = 0.0;
    for (var i = 0; i + 1 < trazado.length; i++) {
      final a = trazado[i];
      final b = trazado[i + 1];
      final largo = plano.distancia(a, b);
      if (largo > 0 && recorrido + largo >= avance) {
        final fraccion = (avance - recorrido) / largo;
        final corte = CoordenadaGeo(
          latitud: a.latitud + (b.latitud - a.latitud) * fraccion,
          longitud: a.longitud + (b.longitud - a.longitud) * fraccion,
        );
        return RecorridoPartido(
          hecho: [...trazado.take(i + 1), corte],
          pendiente: [corte, ...trazado.skip(i + 1)],
        );
      }
      recorrido += largo;
    }
    return RecorridoPartido(hecho: trazado, pendiente: const []);
  }
}

/// Metros que faltan sobre [trazado] para llegar del bus a [destino].
double metrosPorRecorrer({
  required List<CoordenadaGeo> trazado,
  required CoordenadaGeo posicionBus,
  required CoordenadaGeo destino,
}) {
  final plano = _PlanoLocal(posicionBus.latitud);
  if (trazado.length < 2) return plano.distancia(posicionBus, destino);
  return math.max(
    0,
    plano.avanceSobre(trazado, destino) -
        plano.avanceSobre(trazado, posicionBus),
  );
}

/// Pasa coordenadas a metros en un plano; suficiente para distancias de ciudad.
class _PlanoLocal {
  _PlanoLocal(double latitud)
    : _metrosPorGradoLon = 111320 * math.cos(latitud * math.pi / 180);

  static const double _metrosPorGradoLat = 110574;
  final double _metrosPorGradoLon;

  math.Point<double> _punto(CoordenadaGeo c) => math.Point(
    c.longitud * _metrosPorGradoLon,
    c.latitud * _metrosPorGradoLat,
  );

  double distancia(CoordenadaGeo a, CoordenadaGeo b) =>
      _punto(a).distanceTo(_punto(b));

  /// Metros recorridos sobre [linea] hasta el punto más cercano a [posicion].
  double avanceSobre(List<CoordenadaGeo> linea, CoordenadaGeo posicion) {
    final p = _punto(posicion);
    var recorrido = 0.0;
    var avance = 0.0;
    var mejorDistancia = double.infinity;
    for (var i = 0; i + 1 < linea.length; i++) {
      final a = _punto(linea[i]);
      final b = _punto(linea[i + 1]);
      final tramo = b - a;
      final largo = a.distanceTo(b);
      if (largo == 0) continue;
      final desdeA = p - a;
      final fraccion =
          ((desdeA.x * tramo.x + desdeA.y * tramo.y) / (largo * largo)).clamp(
            0.0,
            1.0,
          );
      final distancia = p.distanceTo(a + tramo * fraccion);
      if (distancia < mejorDistancia) {
        mejorDistancia = distancia;
        avance = recorrido + largo * fraccion;
      }
      recorrido += largo;
    }
    return avance;
  }
}
