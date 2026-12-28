import 'dart:math' as math;

import '../../flota_bus/modelos/modelos_flota_bus.dart';

/// Posición sobre un trazado: el punto, el rumbo del tramo y lo recorrido.
typedef PuntoEnRuta = ({
  CoordenadaGeo punto,
  double rumboGrados,
  double metrosDesdeInicio,
});

/// Cálculos geográficos sobre trazados de ruta (escala de ciudad).
abstract final class GeometriaRuta {
  static const double _radioTierra = 6371000.0;

  static double metrosEntre(CoordenadaGeo a, CoordenadaGeo b) {
    double rad(double g) => g * math.pi / 180;
    final dLat = rad(b.latitud - a.latitud);
    final dLon = rad(b.longitud - a.longitud);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(a.latitud)) *
            math.cos(rad(b.latitud)) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * _radioTierra * math.asin(math.sqrt(h));
  }

  static double longitudMetros(List<CoordenadaGeo> linea) {
    var total = 0.0;
    for (var i = 1; i < linea.length; i++) {
      total += metrosEntre(linea[i - 1], linea[i]);
    }
    return total;
  }

  /// Rumbo de [a] hacia [b] en grados (0 = norte, 90 = oriente).
  static double rumbo(CoordenadaGeo a, CoordenadaGeo b) {
    final escala = math.cos(a.latitud * math.pi / 180);
    final dx = (b.longitud - a.longitud) * escala;
    final dy = b.latitud - a.latitud;
    final grados = math.atan2(dx, dy) * 180 / math.pi;
    return (grados + 360) % 360;
  }

  /// Metros recorridos hasta la proyección de [punto] sobre [linea].
  static double proyectar(CoordenadaGeo punto, List<CoordenadaGeo> linea) {
    if (linea.length < 2) return 0;
    final escala = math.cos(punto.latitud * math.pi / 180);
    ({double x, double y}) plano(CoordenadaGeo c) =>
        (x: c.longitud * escala, y: c.latitud);

    final p = plano(punto);
    var mejorDistancia = double.infinity;
    var mejorRecorrido = 0.0;
    var acumulado = 0.0;
    for (var i = 1; i < linea.length; i++) {
      final a = plano(linea[i - 1]);
      final b = plano(linea[i]);
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final largo2 = dx * dx + dy * dy;
      final t = largo2 == 0
          ? 0.0
          : (((p.x - a.x) * dx + (p.y - a.y) * dy) / largo2).clamp(0.0, 1.0);
      final cx = a.x + dx * t;
      final cy = a.y + dy * t;
      final d = (p.x - cx) * (p.x - cx) + (p.y - cy) * (p.y - cy);
      final tramo = metrosEntre(linea[i - 1], linea[i]);
      if (d < mejorDistancia) {
        mejorDistancia = d;
        mejorRecorrido = acumulado + tramo * t;
      }
      acumulado += tramo;
    }
    return mejorRecorrido;
  }

  /// Punto que está a [metros] del inicio de [linea] (acotado a sus extremos).
  static PuntoEnRuta puntoA(List<CoordenadaGeo> linea, double metros) {
    if (linea.length < 2) {
      final unico = linea.isEmpty
          ? const CoordenadaGeo(latitud: 0, longitud: 0)
          : linea.first;
      return (punto: unico, rumboGrados: 0, metrosDesdeInicio: 0);
    }
    var restante = math.max(0.0, metros);
    var recorrido = 0.0;
    for (var i = 1; i < linea.length; i++) {
      final a = linea[i - 1];
      final b = linea[i];
      final tramo = metrosEntre(a, b);
      if (restante <= tramo || i == linea.length - 1) {
        final t = tramo == 0 ? 0.0 : (restante / tramo).clamp(0.0, 1.0);
        return (
          punto: CoordenadaGeo(
            latitud: a.latitud + (b.latitud - a.latitud) * t,
            longitud: a.longitud + (b.longitud - a.longitud) * t,
          ),
          rumboGrados: rumbo(a, b),
          metrosDesdeInicio: recorrido + tramo * t,
        );
      }
      restante -= tramo;
      recorrido += tramo;
    }
    return (punto: linea.last, rumboGrados: 0, metrosDesdeInicio: recorrido);
  }

  /// `true` si un bus con [rumboGrados] en [posicion] va hacia el inicio de
  /// [linea].
  static bool vaDeVuelta(
    CoordenadaGeo posicion,
    double rumboGrados,
    List<CoordenadaGeo> linea,
  ) {
    final tramo = puntoA(linea, proyectar(posicion, linea)).rumboGrados;
    final giro = (rumboGrados - tramo + 540) % 360 - 180;
    return giro.abs() > 90;
  }

  /// Próxima parada por delante de [posicion] sobre [linea], con la distancia
  /// que falta. `null` si no hay paradas por delante. Con [deVuelta] el bus
  /// recorre la línea hacia su inicio.
  static ({ParadaBus parada, double metros})? proximaParada(
    CoordenadaGeo posicion,
    List<CoordenadaGeo> linea,
    List<ParadaBus> paradas, {
    bool deVuelta = false,
  }) {
    if (linea.length < 2 || paradas.isEmpty) return null;
    final avance = proyectar(posicion, linea);
    ({ParadaBus parada, double metros})? mejor;
    for (final parada in paradas) {
      final enRuta = proyectar(
        CoordenadaGeo(latitud: parada.latitud, longitud: parada.longitud),
        linea,
      );
      final faltan = deVuelta ? avance - enRuta : enRuta - avance;
      if (faltan > 15 && (mejor == null || faltan < mejor.metros)) {
        mejor = (parada: parada, metros: faltan);
      }
    }
    return mejor;
  }

  /// Dónde sale, por dónde pasa y dónde vuelve el bus.
  static const int minimoPuntosDesvio = 3;

  /// Recorrido completo con un desvío: conserva [habitual] hasta el primer
  /// punto de [desvio], sigue sus puntos intermedios y retoma la ruta en el
  /// último. Vacío si aún no hay puntos suficientes.
  ///
  /// El primer y el último punto se ajustan a la ruta, y si el tramo se marcó
  /// en sentido contrario al del bus se invierte.
  static List<CoordenadaGeo> empalmarDesvio(
    List<CoordenadaGeo> habitual,
    List<CoordenadaGeo> desvio,
  ) {
    if (habitual.length < 2 || desvio.length < minimoPuntosDesvio) {
      return const [];
    }
    var puntos = desvio;
    var salida = proyectar(puntos.first, habitual);
    var regreso = proyectar(puntos.last, habitual);
    if (salida > regreso) {
      puntos = puntos.reversed.toList();
      (salida, regreso) = (regreso, salida);
    }

    final antes = <CoordenadaGeo>[];
    final despues = <CoordenadaGeo>[];
    var recorrido = 0.0;
    for (var i = 0; i < habitual.length; i++) {
      if (i > 0) recorrido += metrosEntre(habitual[i - 1], habitual[i]);
      // Margen de 1 m para no repetir un vértice que coincide con el empalme.
      if (recorrido < salida - 1) antes.add(habitual[i]);
      if (recorrido > regreso + 1) despues.add(habitual[i]);
    }
    return [
      ...antes,
      puntoA(habitual, salida).punto,
      ...puntos.sublist(1, puntos.length - 1),
      puntoA(habitual, regreso).punto,
      ...despues,
    ];
  }

  /// Distancia máxima entre una parada y el recorrido para que el bus la atienda.
  static const double metrosMaximosAParada = 60;

  /// Paradas de [paradas] por las que ya no pasa el bus con el [desvio].
  static List<ParadaBus> paradasSinServicio(
    List<ParadaBus> paradas,
    List<CoordenadaGeo> desvio,
  ) {
    if (desvio.length < 2) return const [];
    return [
      for (final parada in paradas)
        if (_metrosALinea(parada, desvio) > metrosMaximosAParada) parada,
    ];
  }

  /// Paradas que el bus sigue atendiendo durante el [desvio], numeradas de
  /// nuevo. Vacío si no cambia ninguna: el backend usa entonces las habituales.
  static List<ParadaBus> paradasAlternas(
    List<ParadaBus> paradas,
    List<CoordenadaGeo> desvio,
  ) {
    final fuera = paradasSinServicio(paradas, desvio);
    if (fuera.isEmpty) return const [];
    final siguen = [
      for (final p in paradas)
        if (!fuera.contains(p)) p,
    ];
    return [
      for (final (i, p) in siguen.indexed)
        ParadaBus(
          nombre: p.nombre,
          latitud: p.latitud,
          longitud: p.longitud,
          orden: i + 1,
          referencia: p.referencia,
        ),
    ];
  }

  static double _metrosALinea(ParadaBus parada, List<CoordenadaGeo> linea) {
    final punto = CoordenadaGeo(
      latitud: parada.latitud,
      longitud: parada.longitud,
    );
    return metrosEntre(punto, puntoA(linea, proyectar(punto, linea)).punto);
  }

  /// Punto cardinal en español para un rumbo ("Sur", "Nororiente"...).
  static String puntoCardinal(double grados) {
    const nombres = [
      'Norte',
      'Nororiente',
      'Oriente',
      'Suroriente',
      'Sur',
      'Suroccidente',
      'Occidente',
      'Noroccidente',
    ];
    final indice = (((grados % 360) + 22.5) ~/ 45) % 8;
    return nombres[indice];
  }
}
