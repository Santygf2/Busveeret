import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../modelos/modelos_flota_bus.dart';

/// Generador del estilo JSON oficial de OpenStreetMap para MapLibre GL (100% Open Source).
abstract final class EstiloMapaOsm {
  static const String atribucionOsm = '© OpenStreetMap contributors';

  static String generarEstiloRasterJson() {
    return jsonEncode({
      'version': 8,
      'sources': {
        'osm-tiles': {
          'type': 'raster',
          'tiles': ['https://tile.openstreetmap.org/{z}/{x}/{y}.png'],
          'tileSize': 256,
          'attribution': atribucionOsm,
        },
      },
      'layers': [
        {
          'id': 'osm-layer',
          'type': 'raster',
          'source': 'osm-tiles',
          'minzoom': 0,
          'maxzoom': 19,
        },
      ],
    });
  }
}

/// Marcador de un bus activo sobre el mapa OSM/MapLibre GL.
class MarcadorBusMapa {
  const MarcadorBusMapa({
    required this.viajeId,
    required this.etiqueta,
    required this.coordenada,
    this.etaMinutos,
    this.seleccionado = false,
  });

  final String viajeId;
  final String etiqueta;
  final CoordenadaGeo coordenada;
  final double? etaMinutos;
  final bool seleccionado;
}

/// Mapa reutilizable de Busveeret sobre OpenStreetMap + MapLibre GL.
///
/// En dispositivos Android/iOS/Web con `usarMapLibreNativo: true`, renderiza
/// directamente [MapLibreMap] con tiles OpenStreetMap. En pruebas automatizadas
/// y escritorios sin vista de plataforma activa, renderiza un lienzo táctico
/// georreferenciado con polilíneas, paradas opcionales y marcadores interactivos.
class MapaBusveeretOsm extends StatelessWidget {
  const MapaBusveeretOsm({
    super.key,
    required this.centro,
    this.buses = const [],
    this.rutaResaltada = const [],
    this.paradas = const [],
    this.ubicacionPasajero,
    this.alSeleccionarBus,
    this.altura = 260,
    this.usarMapLibreNativo = false,
    this.modoOscuro = true,
  });

  final CoordenadaGeo centro;
  final List<MarcadorBusMapa> buses;
  final List<CoordenadaGeo> rutaResaltada;
  final List<ParadaBus> paradas;
  final CoordenadaGeo? ubicacionPasajero;
  final ValueChanged<String>? alSeleccionarBus;
  final double altura;
  final bool usarMapLibreNativo;
  final bool modoOscuro;

  bool get _debeUsarMapLibre =>
      usarMapLibreNativo &&
      (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: altura,
        decoration: BoxDecoration(
          color: modoOscuro
              ? ColoresBusveeret.asfalto
              : const Color(0xFFEAF0F4),
          border: Border.all(
            color: modoOscuro
                ? ColoresBusveeret.bordeCabina
                : ColoresBusveeret.bordeClaro,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: [
            if (_debeUsarMapLibre)
              MapLibreMap(
                styleString: EstiloMapaOsm.generarEstiloRasterJson(),
                initialCameraPosition: CameraPosition(
                  target: LatLng(centro.latitud, centro.longitud),
                  zoom: 13.0,
                ),
                myLocationEnabled: false,
                compassEnabled: false,
                rotateGesturesEnabled: false,
              )
            else
              _LienzoTacticoOsm(
                centro: centro,
                buses: buses,
                rutaResaltada: rutaResaltada,
                paradas: paradas,
                ubicacionPasajero: ubicacionPasajero,
                alSeleccionarBus: alSeleccionarBus,
                modoOscuro: modoOscuro,
              ),
            Positioned(
              left: 10,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: ColoresBusveeret.asfalto.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'OSM · MapLibre GL',
                  style: tema.textTheme.labelMedium?.copyWith(
                    color: ColoresBusveeret.tintaClara,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LienzoTacticoOsm extends StatelessWidget {
  const _LienzoTacticoOsm({
    required this.centro,
    required this.buses,
    required this.rutaResaltada,
    required this.paradas,
    required this.ubicacionPasajero,
    required this.alSeleccionarBus,
    required this.modoOscuro,
  });

  final CoordenadaGeo centro;
  final List<MarcadorBusMapa> buses;
  final List<CoordenadaGeo> rutaResaltada;
  final List<ParadaBus> paradas;
  final CoordenadaGeo? ubicacionPasajero;
  final ValueChanged<String>? alSeleccionarBus;
  final bool modoOscuro;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final ancho = constraints.maxWidth;
        final alto = constraints.maxHeight;
        final proyector = _ProyectorGeo.desdePuntos(
          puntos: [
            centro,
            ...rutaResaltada,
            ...buses.map((b) => b.coordenada),
            ...paradas.map(
              (p) => CoordenadaGeo(latitud: p.latitud, longitud: p.longitud),
            ),
            ?ubicacionPasajero,
          ],
          ancho: ancho,
          alto: alto,
        );

        return Stack(
          children: [
            CustomPaint(
              size: Size(ancho, alto),
              painter: _PintorMapaOsm(
                proyector: proyector,
                rutaResaltada: rutaResaltada,
                paradas: paradas,
                ubicacionPasajero: ubicacionPasajero,
                modoOscuro: modoOscuro,
              ),
            ),
            for (final bus in buses)
              _construirMarcadorBus(context, proyector, bus, ancho, alto),
          ],
        );
      },
    );
  }

  Widget _construirMarcadorBus(
    BuildContext context,
    _ProyectorGeo proyector,
    MarcadorBusMapa bus,
    double ancho,
    double alto,
  ) {
    final pos = proyector.proyectar(bus.coordenada);
    final izquierda =
        (pos.dx - 44).clamp(8.0, math.max(8.0, ancho - 108.0)).toDouble();
    final arriba =
        (pos.dy - 18).clamp(8.0, math.max(8.0, alto - 44.0)).toDouble();

    return Positioned(
      left: izquierda,
      top: arriba,
      child: GestureDetector(
        onTap: alSeleccionarBus == null
            ? null
            : () => alSeleccionarBus!(bus.viajeId),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: bus.seleccionado
                ? ColoresBusveeret.rutaCianCabina
                : ColoresBusveeret.superficieCabina,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: bus.seleccionado
                  ? Colors.white
                  : ColoresBusveeret.rutaCianCabina,
              width: bus.seleccionado ? 1.8 : 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.directions_bus_rounded,
                size: 14,
                color: bus.seleccionado
                    ? ColoresBusveeret.asfalto
                    : ColoresBusveeret.rutaCianCabina,
              ),
              const SizedBox(width: 4),
              Text(
                bus.etaMinutos != null
                    ? '${bus.etiqueta} · ${bus.etaMinutos!.ceil()} min'
                    : bus.etiqueta,
                style: TipografiaBusveeret.credencialTabular(
                  color: bus.seleccionado
                      ? ColoresBusveeret.asfalto
                      : ColoresBusveeret.tintaClara,
                  tamano: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProyectorGeo {
  const _ProyectorGeo({
    required this.minLat,
    required this.maxLat,
    required this.minLon,
    required this.maxLon,
    required this.ancho,
    required this.alto,
  });

  final double minLat;
  final double maxLat;
  final double minLon;
  final double maxLon;
  final double ancho;
  final double alto;

  factory _ProyectorGeo.desdePuntos({
    required List<CoordenadaGeo> puntos,
    required double ancho,
    required double alto,
  }) {
    var minLat = puntos.first.latitud;
    var maxLat = puntos.first.latitud;
    var minLon = puntos.first.longitud;
    var maxLon = puntos.first.longitud;

    for (final p in puntos) {
      if (p.latitud < minLat) minLat = p.latitud;
      if (p.latitud > maxLat) maxLat = p.latitud;
      if (p.longitud < minLon) minLon = p.longitud;
      if (p.longitud > maxLon) maxLon = p.longitud;
    }

    const margenMinimo = 0.015;
    if ((maxLat - minLat) < margenMinimo) {
      minLat -= margenMinimo / 2;
      maxLat += margenMinimo / 2;
    }
    if ((maxLon - minLon) < margenMinimo) {
      minLon -= margenMinimo / 2;
      maxLon += margenMinimo / 2;
    }

    return _ProyectorGeo(
      minLat: minLat,
      maxLat: maxLat,
      minLon: minLon,
      maxLon: maxLon,
      ancho: ancho,
      alto: alto,
    );
  }

  Offset proyectar(CoordenadaGeo punto) {
    const relleno = 28.0;
    final xNorm = (punto.longitud - minLon) / (maxLon - minLon);
    final yNorm = (punto.latitud - minLat) / (maxLat - minLat);
    final x = relleno + xNorm * (ancho - relleno * 2);
    final y = (alto - relleno) - yNorm * (alto - relleno * 2);
    return Offset(x, y);
  }
}

class _PintorMapaOsm extends CustomPainter {
  const _PintorMapaOsm({
    required this.proyector,
    required this.rutaResaltada,
    required this.paradas,
    required this.ubicacionPasajero,
    required this.modoOscuro,
  });

  final _ProyectorGeo proyector;
  final List<CoordenadaGeo> rutaResaltada;
  final List<ParadaBus> paradas;
  final CoordenadaGeo? ubicacionPasajero;
  final bool modoOscuro;

  @override
  void paint(Canvas canvas, Size size) {
    // Retícula vial sutil inspirada en señalética urbana
    final pincelGrilla = Paint()
      ..color = (modoOscuro
              ? ColoresBusveeret.bordeCabina
              : ColoresBusveeret.bordeClaro)
          .withValues(alpha: 0.45)
      ..strokeWidth = 1;

    for (var x = 36.0; x < size.width; x += 48) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), pincelGrilla);
    }
    for (var y = 36.0; y < size.height; y += 48) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), pincelGrilla);
    }

    // Polilínea de ruta resaltada
    if (rutaResaltada.length >= 2) {
      final trazo = Path();
      final primero = proyector.proyectar(rutaResaltada.first);
      trazo.moveTo(primero.dx, primero.dy);
      for (var i = 1; i < rutaResaltada.length; i++) {
        final punto = proyector.proyectar(rutaResaltada[i]);
        trazo.lineTo(punto.dx, punto.dy);
      }

      final pincelRuta = Paint()
        ..color = modoOscuro
            ? ColoresBusveeret.rutaCianCabina
            : ColoresBusveeret.rutaCian
        ..strokeWidth = 4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(trazo, pincelRuta);
    }

    // Paradas autorizadas (solo si la empresa las configuró)
    for (final parada in paradas) {
      final pos = proyector.proyectar(
        CoordenadaGeo(latitud: parada.latitud, longitud: parada.longitud),
      );
      canvas.drawCircle(
        pos,
        6,
        Paint()..color = ColoresBusveeret.turnoAmbarCabina,
      );
      canvas.drawCircle(
        pos,
        2.5,
        Paint()..color = ColoresBusveeret.asfalto,
      );
    }

    // Ubicación del pasajero
    if (ubicacionPasajero != null) {
      final pos = proyector.proyectar(ubicacionPasajero!);
      canvas.drawCircle(
        pos,
        11,
        Paint()..color = ColoresBusveeret.operacionVerde.withValues(alpha: 0.25),
      );
      canvas.drawCircle(
        pos,
        5,
        Paint()..color = ColoresBusveeret.operacionVerde,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PintorMapaOsm oldDelegate) => true;
}
