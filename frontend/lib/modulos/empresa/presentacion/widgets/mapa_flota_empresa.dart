import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import 'movimiento_empresa.dart';
import 'trazado_ruta.dart';

/// Utilidades de presentación compartidas por el mapa y la ficha del bus.
abstract final class EtiquetasFlota {
  /// Segundos sin señal a partir de los cuales un bus se marca "Sin señal".
  static const int segundosSinSenal = 60;

  /// Código corto de la ruta: "Ruta E21 - Norte Sur" → "E21".
  static String codigoRuta(String nombre) {
    final codigo = RegExp(r'\b[A-Z]{1,3}\d{1,3}\b').firstMatch(nombre);
    if (codigo != null) return codigo.group(0)!;
    final limpio = nombre.replaceFirst(RegExp(r'^Ruta\s+'), '').trim();
    return limpio.length <= 4 ? limpio : limpio.substring(0, 4);
  }

  /// Código para un bus cuya ruta puede no existir ya (borrada o sin cargar).
  static String codigoDe(RutaBus? ruta) =>
      ruta == null ? '?' : codigoRuta(ruta.nombre);

  static bool sinSenal(ViajeBusActivo viaje, DateTime ahora) =>
      ahora.difference(viaje.ultimaActualizacion).inSeconds >= segundosSinSenal;

  static String haceCuanto(DateTime momento, DateTime ahora) {
    final segundos = math.max(0, ahora.difference(momento).inSeconds);
    if (segundos < 60) return 'hace $segundos s';
    final minutos = segundos ~/ 60;
    if (minutos < 60) return 'hace $minutos min';
    return 'hace ${minutos ~/ 60} h ${minutos % 60} min';
  }
}

/// Mapa en vivo de la flota: rutas vigentes, desvíos, paradas y buses.
///
/// Los buses se desplazan con suavidad entre una lectura del tablero y la
/// siguiente; tocar un bus lo selecciona y tocar el mapa vacío lo suelta.
class MapaFlotaEmpresa extends StatefulWidget {
  const MapaFlotaEmpresa({
    super.key,
    required this.viajes,
    required this.rutas,
    required this.ahora,
    this.seleccionadoId,
    this.alSeleccionar,
    this.altura = 340,
  });

  static const double radioToque = 30;

  final List<ViajeBusActivo> viajes;
  final List<RutaBus> rutas;
  final DateTime ahora;
  final String? seleccionadoId;
  final ValueChanged<String?>? alSeleccionar;
  final double altura;

  @override
  State<MapaFlotaEmpresa> createState() => _MapaFlotaEmpresaState();
}

class _MapaFlotaEmpresaState extends State<MapaFlotaEmpresa>
    with SingleTickerProviderStateMixin {
  late final AnimationController _avance;
  late final CurvedAnimation _curva;
  Map<String, CoordenadaGeo> _desde = {};
  Map<String, CoordenadaGeo> _hasta = {};
  late MarcoMapaRuta _marco;

  @override
  void initState() {
    super.initState();
    _avance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 1,
    );
    _curva = CurvedAnimation(parent: _avance, curve: MovimientoEmpresa.salida);
    _hasta = _posiciones(widget.viajes);
    _desde = _hasta;
    _marco = _calcularMarco();
  }

  @override
  void didUpdateWidget(covariant MapaFlotaEmpresa anterior) {
    super.didUpdateWidget(anterior);
    if (!identical(anterior.rutas, widget.rutas)) _marco = _calcularMarco();
    if (identical(anterior.viajes, widget.viajes)) return;

    // Parte desde donde se ve cada bus ahora mismo, aunque la animación
    // anterior no haya terminado: así nunca salta.
    _desde = _posicionesActuales();
    _hasta = _posiciones(widget.viajes);
    if (MovimientoEmpresa.reducido(context)) {
      _avance.value = 1;
    } else {
      _avance.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _curva.dispose();
    _avance.dispose();
    super.dispose();
  }

  MarcoMapaRuta _calcularMarco() {
    final puntos = [
      for (final r in widget.rutas) ...r.geometria,
      for (final r in widget.rutas)
        if (r.tieneDesvioActivo) ...r.geometriaVigente,
    ];
    if (puntos.isEmpty) {
      puntos.addAll([
        for (final v in widget.viajes)
          CoordenadaGeo(latitud: v.latitud, longitud: v.longitud),
      ]);
    }
    return MarcoMapaRuta.ajustadoA(puntos);
  }

  static Map<String, CoordenadaGeo> _posiciones(List<ViajeBusActivo> viajes) =>
      {
        for (final v in viajes)
          v.id: CoordenadaGeo(latitud: v.latitud, longitud: v.longitud),
      };

  Map<String, CoordenadaGeo> _posicionesActuales() {
    final t = _curva.value;
    return {
      for (final entrada in _hasta.entries)
        entrada.key: _interpolar(_desde[entrada.key], entrada.value, t),
    };
  }

  static CoordenadaGeo _interpolar(
    CoordenadaGeo? desde,
    CoordenadaGeo hasta,
    double t,
  ) {
    if (desde == null) return hasta;
    return CoordenadaGeo(
      latitud: lerpDouble(desde.latitud, hasta.latitud, t)!,
      longitud: lerpDouble(desde.longitud, hasta.longitud, t)!,
    );
  }

  void _tocar(Offset toque, Size tamano) {
    final posiciones = _posicionesActuales();
    String? mejor;
    var mejorDistancia = MapaFlotaEmpresa.radioToque;
    for (final entrada in posiciones.entries) {
      final d = (_marco.aPantalla(entrada.value, tamano) - toque).distance;
      if (d <= mejorDistancia) {
        mejor = entrada.key;
        mejorDistancia = d;
      }
    }
    widget.alSeleccionar?.call(mejor);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final oscuro = tema.brightness == Brightness.dark;
    final rutasPorId = {for (final r in widget.rutas) r.id: r};
    final seleccionado = widget.viajes
        .where((v) => v.id == widget.seleccionadoId)
        .firstOrNull;

    return Semantics(
      label:
          'Mapa de la flota: ${widget.viajes.length} buses en ruta sobre '
          '${widget.rutas.length} rutas',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: tema.colorScheme.outline),
            borderRadius: BorderRadius.circular(14),
          ),
          child: SizedBox(
            height: widget.altura,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, restricciones) {
                final tamano = restricciones.biggest;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => _tocar(d.localPosition, tamano),
                        child: AnimatedBuilder(
                          animation: _curva,
                          builder: (context, _) => CustomPaint(
                            painter: _PintorFlota(
                              marco: _marco,
                              rutas: widget.rutas,
                              buses: [
                                for (final v in widget.viajes)
                                  _BusPintado(
                                    posicion: _interpolar(
                                      _desde[v.id],
                                      _hasta[v.id] ??
                                          CoordenadaGeo(
                                            latitud: v.latitud,
                                            longitud: v.longitud,
                                          ),
                                      _curva.value,
                                    ),
                                    rumbo: v.rumboGrados,
                                    codigo: EtiquetasFlota.codigoDe(
                                      rutasPorId[v.rutaId],
                                    ),
                                    seleccionado: v.id == widget.seleccionadoId,
                                    sinSenal: EtiquetasFlota.sinSenal(
                                      v,
                                      widget.ahora,
                                    ),
                                  ),
                              ],
                              rutaDestacadaId: seleccionado?.rutaId,
                              oscuro: oscuro,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      bottom: 8,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: tema.colorScheme.surface.withValues(
                              alpha: 0.85,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'OSM · MapLibre GL',
                            style: tema.textTheme.labelSmall?.copyWith(
                              color: tema.textTheme.bodyMedium?.color,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _BusPintado {
  const _BusPintado({
    required this.posicion,
    required this.rumbo,
    required this.codigo,
    required this.seleccionado,
    required this.sinSenal,
  });

  final CoordenadaGeo posicion;
  final double rumbo;
  final String codigo;
  final bool seleccionado;
  final bool sinSenal;
}

class _PintorFlota extends CustomPainter {
  _PintorFlota({
    required this.marco,
    required this.rutas,
    required this.buses,
    required this.rutaDestacadaId,
    required this.oscuro,
  });

  final MarcoMapaRuta marco;
  final List<RutaBus> rutas;
  final List<_BusPintado> buses;
  final String? rutaDestacadaId;
  final bool oscuro;

  Color get _fondo =>
      oscuro ? ColoresBusveeret.asfalto : ColoresBusveeret.papelEstacion;
  Color get _cuadricula => oscuro
      ? ColoresBusveeret.bordeCabina.withValues(alpha: 0.55)
      : ColoresBusveeret.bordeClaro;
  Color get _tinta =>
      oscuro ? ColoresBusveeret.tintaClara : ColoresBusveeret.tinta;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _fondo);
    _dibujarCuadricula(canvas, size);

    // Las rutas no destacadas primero, la destacada encima.
    final ordenadas = [...rutas]
      ..sort(
        (a, b) => (a.id == rutaDestacadaId ? 1 : 0).compareTo(
          b.id == rutaDestacadaId ? 1 : 0,
        ),
      );
    for (final ruta in ordenadas) {
      final atenuada = rutaDestacadaId != null && ruta.id != rutaDestacadaId;
      final alfa = atenuada ? 0.3 : 1.0;
      if (ruta.tieneDesvioActivo) {
        _linea(
          canvas,
          size,
          ruta.geometria,
          ColoresBusveeret.rutaCian.withValues(alpha: 0.3 * alfa),
          3,
        );
        _linea(
          canvas,
          size,
          ruta.geometriaVigente,
          ColoresBusveeret.turnoAmbar.withValues(alpha: alfa),
          4,
          punteada: true,
        );
      } else {
        _linea(
          canvas,
          size,
          ruta.geometria,
          ColoresBusveeret.rutaCian.withValues(alpha: 0.85 * alfa),
          4,
        );
      }
      if (ruta.usaParadas) {
        for (final p in ruta.paradas) {
          final centro = marco.aPantalla(
            CoordenadaGeo(latitud: p.latitud, longitud: p.longitud),
            size,
          );
          canvas.drawCircle(centro, 5, Paint()..color = _fondo);
          canvas.drawCircle(
            centro,
            3.5,
            Paint()..color = _tinta.withValues(alpha: alfa),
          );
        }
      }
    }

    // El bus seleccionado se dibuja al final para quedar encima.
    final enOrden = [
      ...buses.where((b) => !b.seleccionado),
      ...buses.where((b) => b.seleccionado),
    ];
    for (final bus in enOrden) {
      _dibujarBus(canvas, size, bus);
    }

    // Etiquetas al final, sin taparse entre sí ni tapar otros buses. El
    // seleccionado elige primero su lugar.
    final ocupados = [
      for (final b in buses)
        Rect.fromCircle(
          center: marco.aPantalla(b.posicion, size),
          radius: _radio(b) + 3,
        ),
    ];
    for (final bus in enOrden.reversed) {
      _dibujarEtiqueta(canvas, size, bus, ocupados);
    }
  }

  void _dibujarCuadricula(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = _cuadricula
      ..strokeWidth = 1;
    const paso = 0.009; // ~1 km
    final inicioLon =
        ((marco.longitudCentro - marco.extensionGrados) / paso).floor() * paso;
    final inicioLat =
        ((marco.latitudCentro - marco.extensionGrados) / paso).floor() * paso;
    for (var i = 0; i < 80; i++) {
      final x = marco
          .aPantalla(
            CoordenadaGeo(latitud: 0, longitud: inicioLon + i * paso),
            size,
          )
          .dx;
      final y = marco
          .aPantalla(
            CoordenadaGeo(latitud: inicioLat + i * paso, longitud: 0),
            size,
          )
          .dy;
      if (x >= 0 && x <= size.width) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), pincel);
      }
      if (y >= 0 && y <= size.height) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), pincel);
      }
    }
  }

  void _linea(
    Canvas canvas,
    Size size,
    List<CoordenadaGeo> puntos,
    Color color,
    double ancho, {
    bool punteada = false,
  }) {
    if (puntos.length < 2) return;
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
      for (var d = 0.0; d < metrica.length; d += 14) {
        canvas.drawPath(metrica.extractPath(d, d + 8), pincel);
      }
    }
  }

  static double _radio(_BusPintado bus) => bus.seleccionado ? 13.0 : 10.0;

  static Color _color(_BusPintado bus) => bus.sinSenal
      ? ColoresBusveeret.tintaClaraSecundaria
      : ColoresBusveeret.operacionVerde;

  void _dibujarBus(Canvas canvas, Size size, _BusPintado bus) {
    final centro = marco.aPantalla(bus.posicion, size);
    final radio = _radio(bus);
    final color = _color(bus);

    if (bus.seleccionado) {
      canvas.drawCircle(
        centro,
        radio + 9,
        Paint()..color = color.withValues(alpha: 0.22),
      );
    }
    canvas.drawCircle(centro, radio + 2.5, Paint()..color = _fondo);
    canvas.drawCircle(centro, radio, Paint()..color = color);

    // Flecha de rumbo (0° = norte, hacia arriba en el mapa).
    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.rotate(bus.rumbo * math.pi / 180);
    final punta = radio * 0.62;
    final flecha = Path()
      ..moveTo(0, -punta)
      ..lineTo(punta * 0.72, punta * 0.6)
      ..lineTo(0, punta * 0.25)
      ..lineTo(-punta * 0.72, punta * 0.6)
      ..close();
    canvas.drawPath(flecha, Paint()..color = ColoresBusveeret.asfalto);
    canvas.restore();
  }

  /// Pastilla con el código de la ruta: prueba arriba, abajo, derecha e
  /// izquierda del bus y usa el primer lugar libre.
  void _dibujarEtiqueta(
    Canvas canvas,
    Size size,
    _BusPintado bus,
    List<Rect> ocupados,
  ) {
    final centro = marco.aPantalla(bus.posicion, size);
    final radio = _radio(bus);
    final color = _color(bus);
    final texto = TextPainter(
      text: TextSpan(
        text: bus.codigo,
        style: TextStyle(
          color: oscuro ? ColoresBusveeret.tintaClara : ColoresBusveeret.tinta,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final ancho = texto.width + 12;
    final alto = texto.height + 4;
    final separacion = radio + 6;
    final candidatos =
        [
          Offset(centro.dx - ancho / 2, centro.dy - separacion - alto),
          Offset(centro.dx - ancho / 2, centro.dy + separacion),
          Offset(centro.dx + separacion, centro.dy - alto / 2),
          Offset(centro.dx - separacion - ancho, centro.dy - alto / 2),
        ].map((o) {
          final x = o.dx
              .clamp(4.0, math.max(4.0, size.width - ancho - 4))
              .toDouble();
          final y = o.dy
              .clamp(4.0, math.max(4.0, size.height - alto - 4))
              .toDouble();
          return Rect.fromLTWH(x, y, ancho, alto);
        }).toList();
    final propio = Rect.fromCircle(center: centro, radius: radio + 3);
    final lugar = candidatos.firstWhere(
      (r) => !ocupados.any((o) => o != propio && o.overlaps(r)),
      orElse: () => candidatos.first,
    );
    ocupados.add(lugar);
    final izquierda = lugar.left;
    final arriba = lugar.top;
    final caja = RRect.fromRectAndRadius(lugar, const Radius.circular(6));
    canvas.drawRRect(
      caja,
      Paint()
        ..color = oscuro ? ColoresBusveeret.superficieCabina : Colors.white,
    );
    canvas.drawRRect(
      caja,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    texto.paint(canvas, Offset(izquierda + 6, arriba + 2));
  }

  @override
  bool shouldRepaint(covariant _PintorFlota anterior) => true;
}
