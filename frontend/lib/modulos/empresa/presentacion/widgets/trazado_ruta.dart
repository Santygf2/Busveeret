import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';

/// Recuadro geográfico que se dibuja y su conversión a pantalla.
class MarcoMapaRuta {
  const MarcoMapaRuta({
    required this.latitudCentro,
    required this.longitudCentro,
    required this.extensionGrados,
  });

  /// Recuadro fijo de Cali (unos 18 km por lado) usado al trazar.
  static const MarcoMapaRuta cali = MarcoMapaRuta(
    latitudCentro: 3.43,
    longitudCentro: -76.525,
    extensionGrados: 0.16,
  );

  /// Recuadro ajustado a los puntos dados, con margen.
  factory MarcoMapaRuta.ajustadoA(List<CoordenadaGeo> puntos) {
    if (puntos.isEmpty) return cali;
    var minLat = puntos.first.latitud, maxLat = minLat;
    var minLon = puntos.first.longitud, maxLon = minLon;
    for (final p in puntos) {
      minLat = math.min(minLat, p.latitud);
      maxLat = math.max(maxLat, p.latitud);
      minLon = math.min(minLon, p.longitud);
      maxLon = math.max(maxLon, p.longitud);
    }
    final extension = math.max(
      0.02,
      math.max(maxLat - minLat, maxLon - minLon) * 1.35,
    );
    return MarcoMapaRuta(
      latitudCentro: (minLat + maxLat) / 2,
      longitudCentro: (minLon + maxLon) / 2,
      extensionGrados: extension,
    );
  }

  final double latitudCentro;
  final double longitudCentro;
  final double extensionGrados;

  /// Convierte una coordenada a un punto dentro de [tamano] (cabe completo).
  Offset aPantalla(CoordenadaGeo c, Size tamano) {
    final lado = math.min(tamano.width, tamano.height);
    final origen = Offset(
      (tamano.width - lado) / 2,
      (tamano.height - lado) / 2,
    );
    final x = (c.longitud - longitudCentro) / extensionGrados + 0.5;
    final y = 0.5 - (c.latitud - latitudCentro) / extensionGrados;
    return origen + Offset(x * lado, y * lado);
  }

  CoordenadaGeo aCoordenada(Offset punto, Size tamano) {
    final lado = math.min(tamano.width, tamano.height);
    final origen = Offset(
      (tamano.width - lado) / 2,
      (tamano.height - lado) / 2,
    );
    final relativo = (punto - origen) / lado;
    double redondear(double v) => (v * 100000).roundToDouble() / 100000;
    return CoordenadaGeo(
      latitud: redondear(latitudCentro + (0.5 - relativo.dy) * extensionGrados),
      longitud: redondear(
        longitudCentro + (relativo.dx - 0.5) * extensionGrados,
      ),
    );
  }
}

/// Utilidades de distancia sobre un trazado.
abstract final class MedidasTrazado {
  static double metrosEntre(CoordenadaGeo a, CoordenadaGeo b) {
    const radioTierra = 6371000.0;
    double rad(double g) => g * math.pi / 180;
    final dLat = rad(b.latitud - a.latitud);
    final dLon = rad(b.longitud - a.longitud);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(a.latitud)) *
            math.cos(rad(b.latitud)) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * radioTierra * math.asin(math.sqrt(h));
  }

  static double longitudKm(List<CoordenadaGeo> trazado) {
    var total = 0.0;
    for (var i = 1; i < trazado.length; i++) {
      total += metrosEntre(trazado[i - 1], trazado[i]);
    }
    return total / 1000;
  }

  static String longitudTexto(List<CoordenadaGeo> trazado) {
    final km = longitudKm(trazado);
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }
}

/// Colores del dibujo según el tema (oscuro de cabina o claro de estación).
class _PaletaTrazado {
  factory _PaletaTrazado.de(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return _PaletaTrazado._(
      fondo: oscuro ? ColoresBusveeret.asfalto : ColoresBusveeret.papelEstacion,
      cuadricula: oscuro
          ? ColoresBusveeret.bordeCabina.withValues(alpha: 0.55)
          : ColoresBusveeret.bordeClaro,
      ruta: ColoresBusveeret.rutaCian,
      desvio: ColoresBusveeret.turnoAmbar,
      parada: oscuro ? ColoresBusveeret.tintaClara : ColoresBusveeret.tinta,
      textoParada: oscuro
          ? ColoresBusveeret.asfalto
          : ColoresBusveeret.tintaClara,
      fondoTexto: oscuro ? ColoresBusveeret.superficieCabina : Colors.white,
    );
  }

  const _PaletaTrazado._({
    required this.fondo,
    required this.cuadricula,
    required this.ruta,
    required this.desvio,
    required this.parada,
    required this.textoParada,
    required this.fondoTexto,
  });

  final Color fondo;
  final Color cuadricula;
  final Color ruta;
  final Color desvio;
  final Color parada;
  final Color textoParada;
  final Color fondoTexto;
}

class _PintorTrazado extends CustomPainter {
  _PintorTrazado({
    required this.marco,
    required this.trazado,
    required this.paradas,
    required this.desvio,
    required this.paleta,
    required this.detallado,
    this.marcasDesvio = const [],
  });

  final MarcoMapaRuta marco;
  final List<CoordenadaGeo> trazado;
  final List<CoordenadaGeo> paradas;
  final List<CoordenadaGeo> desvio;
  final _PaletaTrazado paleta;
  final bool detallado;

  /// Puntos que la persona va tocando al dibujar un desvío.
  final List<CoordenadaGeo> marcasDesvio;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = paleta.fondo);

    // Cuadrícula aproximada de 1 km (0,009°) como referencia de escala.
    final pincelCuadricula = Paint()
      ..color = paleta.cuadricula
      ..strokeWidth = 1;
    const paso = 0.009;
    final inicioLon =
        ((marco.longitudCentro - marco.extensionGrados) / paso).floor() * paso;
    final inicioLat =
        ((marco.latitudCentro - marco.extensionGrados) / paso).floor() * paso;
    for (var i = 0; i < 60; i++) {
      final lon = inicioLon + i * paso;
      final lat = inicioLat + i * paso;
      final x = marco
          .aPantalla(CoordenadaGeo(latitud: 0, longitud: lon), size)
          .dx;
      final y = marco
          .aPantalla(CoordenadaGeo(latitud: lat, longitud: 0), size)
          .dy;
      if (x >= 0 && x <= size.width) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), pincelCuadricula);
      }
      if (y >= 0 && y <= size.height) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), pincelCuadricula);
      }
    }

    if (desvio.length >= 2) {
      _dibujarLinea(
        canvas,
        size,
        desvio,
        paleta.desvio,
        ancho: detallado ? 4 : 3,
        punteada: true,
      );
    }
    if (trazado.length >= 2) {
      _dibujarLinea(
        canvas,
        size,
        trazado,
        desvio.length >= 2 ? paleta.ruta.withValues(alpha: 0.45) : paleta.ruta,
        ancho: detallado ? 5 : 3.5,
      );
    }

    // Vértices mientras se traza.
    if (detallado && marcasDesvio.isEmpty) {
      final pincelVertice = Paint()..color = paleta.ruta;
      for (final p in trazado) {
        canvas.drawCircle(marco.aPantalla(p, size), 3.5, pincelVertice);
      }
    }

    // Paradas numeradas.
    for (var i = 0; i < paradas.length; i++) {
      final centro = marco.aPantalla(paradas[i], size);
      final radio = detallado ? 10.0 : 5.0;
      canvas.drawCircle(centro, radio + 2, Paint()..color = paleta.fondo);
      canvas.drawCircle(centro, radio, Paint()..color = paleta.parada);
      if (detallado) {
        _texto(canvas, '${i + 1}', centro, paleta.textoParada, 11);
      }
    }

    // Extremos: A (origen) y B (destino).
    if (trazado.isNotEmpty) {
      _extremo(
        canvas,
        marco.aPantalla(trazado.first, size),
        'A',
        _esParada(trazado.first),
      );
      if (trazado.length > 1) {
        _extremo(
          canvas,
          marco.aPantalla(trazado.last, size),
          'B',
          _esParada(trazado.last),
        );
      }
    }

    for (final p in marcasDesvio) {
      final centro = marco.aPantalla(p, size);
      canvas.drawCircle(centro, 8, Paint()..color = paleta.fondo);
      canvas.drawCircle(centro, 6, Paint()..color = paleta.desvio);
    }
  }

  void _dibujarLinea(
    Canvas canvas,
    Size size,
    List<CoordenadaGeo> puntos,
    Color color, {
    required double ancho,
    bool punteada = false,
  }) {
    final pincel = Paint()
      ..color = color
      ..strokeWidth = ancho
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final camino = Path();
    for (var i = 0; i < puntos.length; i++) {
      final o = marco.aPantalla(puntos[i], size);
      i == 0 ? camino.moveTo(o.dx, o.dy) : camino.lineTo(o.dx, o.dy);
    }
    if (!punteada) {
      canvas.drawPath(camino, pincel);
      return;
    }
    for (final metrica in camino.computeMetrics()) {
      var distancia = 0.0;
      while (distancia < metrica.length) {
        canvas.drawPath(metrica.extractPath(distancia, distancia + 8), pincel);
        distancia += 14;
      }
    }
  }

  bool _esParada(CoordenadaGeo punto) => paradas.any(
    (p) =>
        (p.latitud - punto.latitud).abs() < 1e-7 &&
        (p.longitud - punto.longitud).abs() < 1e-7,
  );

  /// Marcador A/B; si además es parada lleva un anillo del color de parada.
  void _extremo(Canvas canvas, Offset centro, String letra, bool esParada) {
    final radio = detallado ? 11.0 : 7.0;
    if (esParada) {
      canvas.drawCircle(centro, radio + 5, Paint()..color = paleta.parada);
    }
    canvas.drawCircle(centro, radio + 2, Paint()..color = paleta.fondo);
    canvas.drawCircle(centro, radio, Paint()..color = paleta.ruta);
    _texto(canvas, letra, centro, Colors.white, detallado ? 11 : 8);
  }

  void _texto(
    Canvas canvas,
    String texto,
    Offset centro,
    Color color,
    double tamano,
  ) {
    final pintor = TextPainter(
      text: TextSpan(
        text: texto,
        style: TextStyle(
          color: color,
          fontSize: tamano,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    pintor.paint(canvas, centro - Offset(pintor.width / 2, pintor.height / 2));
  }

  @override
  bool shouldRepaint(covariant _PintorTrazado anterior) =>
      anterior.trazado != trazado ||
      anterior.paradas != paradas ||
      anterior.desvio != desvio ||
      anterior.marcasDesvio != marcasDesvio ||
      anterior.paleta.fondo != paleta.fondo ||
      anterior.marco != marco;
}

/// Vista previa de una ruta: trazado, paradas y desvío (si lo hay).
class VistaTrazadoRuta extends StatelessWidget {
  const VistaTrazadoRuta({super.key, required this.ruta, this.altura = 120});

  final RutaBus ruta;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final desvio = ruta.tieneDesvioActivo
        ? ruta.geometriaVigente
        : const <CoordenadaGeo>[];
    final paradas = [
      for (final p in ruta.usaParadas ? ruta.paradas : const <ParadaBus>[])
        CoordenadaGeo(latitud: p.latitud, longitud: p.longitud),
    ];
    return Semantics(
      label:
          'Trazado de ${ruta.nombre}: ${MedidasTrazado.longitudTexto(ruta.geometria)}'
          '${ruta.tieneDesvioActivo ? ', con desvío temporal' : ''}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: altura,
          width: double.infinity,
          child: CustomPaint(
            painter: _PintorTrazado(
              marco: MarcoMapaRuta.ajustadoA([...ruta.geometria, ...desvio]),
              trazado: ruta.geometria,
              paradas: paradas,
              desvio: desvio,
              paleta: _PaletaTrazado.de(context),
              detallado: false,
            ),
          ),
        ),
      ),
    );
  }
}

/// Lienzo para dibujar un desvío sobre la ruta habitual, que queda de fondo.
class EditorDesvioRuta extends StatelessWidget {
  const EditorDesvioRuta({
    super.key,
    required this.ruta,
    required this.puntos,
    required this.desvio,
    required this.alAgregarPunto,
  });

  final RutaBus ruta;

  /// Puntos tocados por la persona.
  final List<CoordenadaGeo> puntos;

  /// Recorrido completo resultante (vacío mientras faltan puntos).
  final List<CoordenadaGeo> desvio;
  final ValueChanged<CoordenadaGeo> alAgregarPunto;

  @override
  Widget build(BuildContext context) {
    // Ajustado solo a la ruta: si siguiera al desvío, el mapa saltaría con
    // cada toque.
    final marco = MarcoMapaRuta.ajustadoA(ruta.geometria);
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, restricciones) {
          final tamano = restricciones.biggest;
          return Semantics(
            label:
                'Mapa del desvío de ${ruta.nombre} con '
                '${puntos.length == 1 ? '1 punto' : '${puntos.length} puntos'}. '
                'Toca el mapa para agregar un punto.',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (detalle) => alAgregarPunto(
                  marco.aCoordenada(detalle.localPosition, tamano),
                ),
                child: CustomPaint(
                  size: tamano,
                  painter: _PintorTrazado(
                    marco: marco,
                    trazado: ruta.geometria,
                    paradas: [
                      if (ruta.usaParadas)
                        for (final p in ruta.paradas)
                          CoordenadaGeo(
                            latitud: p.latitud,
                            longitud: p.longitud,
                          ),
                    ],
                    desvio: desvio,
                    paleta: _PaletaTrazado.de(context),
                    detallado: true,
                    marcasDesvio: puntos,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

enum ModoEditorTrazado { trazar, paradas }

/// Lienzo para trazar una ruta tocando el mapa y marcar sus paradas.
///
/// En modo [ModoEditorTrazado.trazar] cada toque agrega un punto al final.
/// En modo [ModoEditorTrazado.paradas] tocar un punto del trazado lo marca o
/// desmarca como parada.
class EditorTrazadoRuta extends StatelessWidget {
  const EditorTrazadoRuta({
    super.key,
    required this.trazado,
    required this.paradas,
    required this.modo,
    required this.alAgregarPunto,
    required this.alAlternarParada,
  });

  static const double radioToque = 22;

  final List<CoordenadaGeo> trazado;
  final List<CoordenadaGeo> paradas;
  final ModoEditorTrazado modo;
  final ValueChanged<CoordenadaGeo> alAgregarPunto;
  final ValueChanged<int> alAlternarParada;

  @override
  Widget build(BuildContext context) {
    const marco = MarcoMapaRuta.cali;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, restricciones) {
          final tamano = restricciones.biggest;
          return Semantics(
            label: _descripcion(),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (detalle) {
                  final toque = detalle.localPosition;
                  if (modo == ModoEditorTrazado.trazar) {
                    alAgregarPunto(marco.aCoordenada(toque, tamano));
                    return;
                  }
                  var mejor = -1;
                  var mejorDistancia = radioToque;
                  for (var i = 0; i < trazado.length; i++) {
                    final d =
                        (marco.aPantalla(trazado[i], tamano) - toque).distance;
                    if (d <= mejorDistancia) {
                      mejor = i;
                      mejorDistancia = d;
                    }
                  }
                  if (mejor != -1) alAlternarParada(mejor);
                },
                child: CustomPaint(
                  size: tamano,
                  painter: _PintorTrazado(
                    marco: marco,
                    trazado: trazado,
                    paradas: paradas,
                    desvio: const [],
                    paleta: _PaletaTrazado.de(context),
                    detallado: true,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Lo que oye quien usa lector de pantalla sobre el lienzo del editor.
  String _descripcion() {
    final puntos = trazado.length == 1 ? '1 punto' : '${trazado.length} puntos';
    final marcadas = paradas.length == 1
        ? '1 parada'
        : '${paradas.length} paradas';
    final accion = modo == ModoEditorTrazado.trazar
        ? 'Toca el mapa para agregar un punto al trazado.'
        : 'Toca un punto del trazado para marcarlo o quitarlo como parada.';
    return 'Mapa de la ruta con $puntos y $marcadas. $accion';
  }
}
