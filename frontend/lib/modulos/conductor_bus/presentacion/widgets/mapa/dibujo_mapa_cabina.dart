import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../../app/tema/colores_busveeret.dart';
import '../../../../flota_bus/modelos/modelos_flota_bus.dart';
import 'datos_mapa_cabina.dart';

/// Dibuja el bus como un círculo con una flecha hacia donde va.
void pintarBus(
  Canvas canvas,
  Offset centro,
  double radio, {
  double rumboGrados = 0,
}) {
  canvas.drawCircle(
    centro,
    radio * 1.55,
    Paint()..color = ColoresBusveeret.rutaCianCabina.withValues(alpha: 0.24),
  );
  canvas.drawCircle(
    centro,
    radio,
    Paint()..color = ColoresBusveeret.tintaClara,
  );
  canvas.drawCircle(
    centro,
    radio * 0.82,
    Paint()..color = const Color(0xFF0B7285),
  );
  canvas.save();
  canvas.translate(centro.dx, centro.dy);
  canvas.rotate(rumboGrados * math.pi / 180);
  final flecha = Path()
    ..moveTo(0, -radio * 0.56)
    ..lineTo(radio * 0.44, radio * 0.42)
    ..lineTo(0, radio * 0.18)
    ..lineTo(-radio * 0.44, radio * 0.42)
    ..close();
  canvas.drawPath(flecha, Paint()..color = ColoresBusveeret.tintaClara);
  canvas.restore();
}

/// Imagen PNG del bus mirando al norte, para el mapa de calles.
Future<Uint8List> crearImagenBus({int lado = 132}) async {
  final grabadora = ui.PictureRecorder();
  final centro = Offset(lado / 2, lado / 2);
  pintarBus(Canvas(grabadora), centro, lado / 3.3);
  final dibujo = grabadora.endRecording();
  final imagen = await dibujo.toImage(lado, lado);
  final bytes = await imagen.toByteData(format: ui.ImageByteFormat.png);
  imagen.dispose();
  dibujo.dispose();
  return bytes!.buffer.asUint8List();
}

/// Croquis de la ruta sin calles: se ve mientras cargan o si no hay señal.
class PintorCroquisRuta extends CustomPainter {
  const PintorCroquisRuta(this.datos);

  final DatosMapaCabina datos;

  @override
  void paint(Canvas canvas, Size size) {
    final cuadricula = Paint()
      ..color = ColoresBusveeret.bordeCabina.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (var x = 24.0; x < size.width; x += 48) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), cuadricula);
    }
    for (var y = 24.0; y < size.height; y += 48) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), cuadricula);
    }

    final ubicar = _ajustar(datos.puntosVisibles, size);
    _linea(canvas, datos.trazado, ubicar, ColoresBusveeret.asfalto, 10);
    _linea(canvas, datos.recorrido.hecho, ubicar, const Color(0xFF4B5D70), 5);
    _linea(
      canvas,
      datos.recorrido.pendiente,
      ubicar,
      ColoresBusveeret.rutaCianCabina,
      5,
    );

    for (var i = 0; i < datos.paradas.length; i++) {
      final parada = datos.paradas[i];
      final centro = ubicar(
        CoordenadaGeo(latitud: parada.latitud, longitud: parada.longitud),
      );
      final esProxima = i == datos.progreso.indiceProxima;
      final radio = esProxima ? 8.0 : 5.5;
      canvas.drawCircle(
        centro,
        radio,
        Paint()
          ..color = datos.progreso.yaPaso(i)
              ? const Color(0xFF6B7F93)
              : ColoresBusveeret.tintaClara,
      );
      canvas.drawCircle(
        centro,
        radio * 0.55,
        Paint()
          ..color = esProxima
              ? ColoresBusveeret.turnoAmbarCabina
              : ColoresBusveeret.asfalto,
      );
    }
    pintarBus(
      canvas,
      ubicar(datos.posicionBus),
      13,
      rumboGrados: datos.rumboGrados,
    );
  }

  /// Escala los puntos al lienzo sin deformar la ruta.
  static Offset Function(CoordenadaGeo) _ajustar(
    List<CoordenadaGeo> puntos,
    Size size,
  ) {
    final lats = puntos.map((p) => p.latitud);
    final minLat = lats.reduce(math.min);
    final maxLat = lats.reduce(math.max);
    final factorLon = math.cos((minLat + maxLat) / 2 * math.pi / 180);
    final xs = puntos.map((p) => p.longitud * factorLon);
    final minX = xs.reduce(math.min);
    final maxX = xs.reduce(math.max);
    const margen = EdgeInsets.fromLTRB(30, 78, 64, 30);
    final util = margen.deflateRect(Offset.zero & size);
    final escala = math.min(
      util.width / math.max(maxX - minX, 0.004),
      util.height / math.max(maxLat - minLat, 0.004),
    );
    return (p) => Offset(
      util.center.dx + (p.longitud * factorLon - (minX + maxX) / 2) * escala,
      util.center.dy - (p.latitud - (minLat + maxLat) / 2) * escala,
    );
  }

  static void _linea(
    Canvas canvas,
    List<CoordenadaGeo> puntos,
    Offset Function(CoordenadaGeo) ubicar,
    Color color,
    double ancho,
  ) {
    if (puntos.length < 2) return;
    canvas.drawPath(
      Path()..addPolygon([for (final p in puntos) ubicar(p)], false),
      Paint()
        ..color = color
        ..strokeWidth = ancho
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(PintorCroquisRuta anterior) => anterior.datos != datos;
}
