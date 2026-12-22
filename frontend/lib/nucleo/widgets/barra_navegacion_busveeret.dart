import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema/colores_busveeret.dart';

/// Modelo reutilizable de un apartado en [BarraNavegacionBusveeret].
///
/// Permite configurar listas distintas de destinos según el rol activo
/// (Pasajero, Conductor de Bus, Empresa o SuperAdmin).
class DestinoNavegacionBusveeret {
  const DestinoNavegacionBusveeret({
    required this.etiqueta,
    required this.iconoInactivo,
    required this.iconoActivo,
    this.tooltip,
  });

  final String etiqueta;
  final IconData iconoInactivo;
  final IconData iconoActivo;
  final String? tooltip;
}

/// Barra de navegación inferior futurista de BusVeeret con:
/// - Superficie azul medianoche translúcida con reflejo cian focalizado en el
///   borde curvo superior (y adaptación limpia en tema claro).
/// - Muesca cóncava fluida dibujada con [CustomPainter] y brillo especular.
/// - Orbe flotante luminoso con trayectoria parabólica proporcional a la
///   distancia, micro-elasticidad al aterrizar e intercambio suave de ícono.
class BarraNavegacionBusveeret extends StatefulWidget {
  const BarraNavegacionBusveeret({
    super.key,
    required this.destinos,
    required this.indiceActual,
    required this.alSeleccionar,
    this.duracionAnimacion = const Duration(milliseconds: 540),
  }) : assert(destinos.length >= 2, 'Se requieren al menos 2 destinos.');

  final List<DestinoNavegacionBusveeret> destinos;
  final int indiceActual;
  final ValueChanged<int> alSeleccionar;
  final Duration duracionAnimacion;

  @override
  State<BarraNavegacionBusveeret> createState() =>
      _BarraNavegacionBusveeretState();
}

class _BarraNavegacionBusveeretState extends State<BarraNavegacionBusveeret>
    with SingleTickerProviderStateMixin {
  static const double _alturaBarra = 70;
  static const double _margenSuperiorVuelo = 28;
  static const double _tamanoBolita = 52;

  late final AnimationController _controlador;
  late int _indiceOrigen;
  late int _indiceDestino;

  @override
  void initState() {
    super.initState();
    _indiceOrigen = widget.indiceActual.clamp(0, widget.destinos.length - 1);
    _indiceDestino = _indiceOrigen;
    _controlador = AnimationController(
      vsync: this,
      duration: widget.duracionAnimacion,
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant BarraNavegacionBusveeret oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nuevoIndice =
        widget.indiceActual.clamp(0, widget.destinos.length - 1);
    if (nuevoIndice != _indiceDestino) {
      _iniciarTransicionHacia(nuevoIndice);
    }
  }

  void _iniciarTransicionHacia(int nuevoIndice) {
    _indiceOrigen = _indiceDestino;
    _indiceDestino = nuevoIndice;
    _controlador
      ..reset()
      ..forward();
  }

  void _alTocarDestino(int indice) {
    if (indice == widget.indiceActual) return;
    HapticFeedback.selectionClick();
    _iniciarTransicionHacia(indice);
    widget.alSeleccionar(indice);
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esOscuro = tema.brightness == Brightness.dark;
    final paddingInferior = MediaQuery.paddingOf(context).bottom;

    final colorSuperficieSuperior =
        esOscuro ? const Color(0xFF0A172B) : const Color(0xFFEDF2F7);
    final colorSuperficieInferior =
        esOscuro ? const Color(0xFF050D1A) : const Color(0xFFE2E8F0);
    final colorBordeSuperior = esOscuro
        ? const Color(0xFF7DD3FC).withValues(alpha: 0.20)
        : const Color(0xFFCBD5E1);
    final colorBrilloMuesca = esOscuro
        ? const Color(0xFF38BDF8).withValues(alpha: 0.72)
        : ColoresBusveeret.rutaCian.withValues(alpha: 0.60);
    final colorSombra = esOscuro
        ? Colors.black.withValues(alpha: 0.48)
        : Colors.black.withValues(alpha: 0.08);

    final colorIconoInactivo =
        esOscuro ? const Color(0xFF7C92AE) : const Color(0xFF5B6B7C);
    final colorEtiquetaActiva =
        esOscuro ? const Color(0xFF7DD3FC) : const Color(0xFF0E7C90);

    final cantidad = widget.destinos.length;
    final alturaTotal = _alturaBarra + _margenSuperiorVuelo + paddingInferior;

    return Container(
      color: esOscuro ? const Color(0xFF040B16) : Colors.transparent,
      height: alturaTotal,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final anchoTotal = constraints.maxWidth;
          final anchoItem = anchoTotal / cantidad;

          double centroDe(int indice) => anchoItem * indice + (anchoItem / 2);

          return AnimatedBuilder(
            animation: _controlador,
            builder: (context, _) {
              final t = _controlador.value;
              final xOrigen = centroDe(_indiceOrigen);
              final xDestino = centroDe(_indiceDestino);
              final distanciaSaltos = (_indiceDestino - _indiceOrigen).abs();

              // 1. Desplazamiento horizontal sedoso
              final progresoX = Curves.easeInOutQuart.transform(t);
              final xBolita = xOrigen + (xDestino - xOrigen) * progresoX;

              // 2. Arco parabólico proporcional a la distancia entre apartados
              final enVuelo = t < 1.0 && _indiceOrigen != _indiceDestino;
              final alturaArco = (16.0 + distanciaSaltos * 3.0).clamp(16.0, 24.0);
              final saltoY =
                  enVuelo ? math.sin(math.pi * t) * alturaArco : 0.0;

              // 3. Muesca cóncava en 3 fases: despegue -> tránsito plano -> aterrizaje elástico
              double profundidadMuesca;
              double centroMuescaX;
              if (!enVuelo) {
                profundidadMuesca = 1.0;
                centroMuescaX = xDestino;
              } else if (t < 0.26) {
                final p1 = Curves.easeInOutCubic.transform(t / 0.26);
                profundidadMuesca = 1.0 - p1;
                centroMuescaX = xOrigen;
              } else if (t <= 0.70) {
                profundidadMuesca = 0.0;
                centroMuescaX = xBolita;
              } else {
                final p3 = ((t - 0.70) / 0.30).clamp(0.0, 1.0);
                profundidadMuesca =
                    Curves.easeOutBack.transform(p3).clamp(0.0, 1.06);
                centroMuescaX = xDestino;
              }

              // Micro-elasticidad orgánica en vuelo y aterrizaje
              double escalaX = 1.0;
              double escalaY = 1.0;
              if (enVuelo) {
                if (t > 0.70) {
                  final p = ((t - 0.70) / 0.30).clamp(0.0, 1.0);
                  final rebote = math.sin(math.pi * p) * 0.06;
                  escalaX = 1.0 + rebote;
                  escalaY = 1.0 - rebote * 0.85;
                } else {
                  final impulso = math.sin(math.pi * t) * 0.05;
                  escalaX = 1.0 - impulso * 0.5;
                  escalaY = 1.0 + impulso;
                }
              }

              final indiceIconoBolita =
                  t < 0.48 ? _indiceOrigen : _indiceDestino;
              final destinoBolita = widget.destinos[indiceIconoBolita];
              final opacidadIconoBolita = !enVuelo
                  ? 1.0
                  : ((t - 0.48).abs() / 0.16).clamp(0.25, 1.0);

              const topReposoBolita = _margenSuperiorVuelo - 17.0;
              final topBolita = (topReposoBolita - saltoY).clamp(2.0, 40.0);

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // Fondo curvo futurista con muesca cóncava y reflejo cian focalizado
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _PintorBarraConcavaFuturista(
                        topBarra: _margenSuperiorVuelo,
                        centroMuescaX: centroMuescaX,
                        profundidadNormalizada: profundidadMuesca,
                        colorSuperficieSuperior: colorSuperficieSuperior,
                        colorSuperficieInferior: colorSuperficieInferior,
                        colorBordeSuperior: colorBordeSuperior,
                        colorBrilloMuesca: colorBrilloMuesca,
                        colorSombra: colorSombra,
                      ),
                    ),
                  ),

                  // Íconos y etiquetas de cada apartado
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _margenSuperiorVuelo,
                    height: _alturaBarra,
                    child: Row(
                      children: List.generate(cantidad, (indice) {
                        final destino = widget.destinos[indice];
                        final esDestinoActivo = indice == _indiceDestino;
                        final ocultarIconoBase =
                            (esDestinoActivo && (!enVuelo || t >= 0.70)) ||
                                (indice == _indiceOrigen && enVuelo && t < 0.26);

                        return Expanded(
                          child: Semantics(
                            button: true,
                            selected: esDestinoActivo,
                            label: destino.tooltip ?? destino.etiqueta,
                            child: InkWell(
                              onTap: () => _alTocarDestino(indice),
                              splashColor: Colors.transparent,
                              highlightColor: Colors.transparent,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 7,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    AnimatedOpacity(
                                      duration:
                                          const Duration(milliseconds: 150),
                                      opacity: ocultarIconoBase ? 0.0 : 1.0,
                                      child: Icon(
                                        destino.iconoInactivo,
                                        size: 22,
                                        color: colorIconoInactivo,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    AnimatedDefaultTextStyle(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      style: GoogleFonts.barlow(
                                        fontSize: 11.5,
                                        letterSpacing: 0.15,
                                        fontWeight: esDestinoActivo
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: esDestinoActivo
                                            ? colorEtiquetaActiva
                                            : colorIconoInactivo,
                                      ),
                                      child: Text(
                                        destino.etiqueta,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      curve: Curves.easeOutCubic,
                                      width: esDestinoActivo ? 16 : 0,
                                      height: 2.2,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(2),
                                        color: colorEtiquetaActiva,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),

                  // Orbe flotante futurista con halo luminoso y trayectoria parabólica
                  Positioned(
                    left: xBolita - (_tamanoBolita / 2),
                    top: topBolita,
                    child: IgnorePointer(
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.diagonal3Values(escalaX, escalaY, 1),
                        child: Container(
                          width: _tamanoBolita,
                          height: _tamanoBolita,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF38BDF8),
                                Color(0xFF1D7AFC),
                                Color(0xFF0B52DE),
                              ],
                            ),
                            border: Border.all(
                              color: const Color(0xFFBAE6FD)
                                  .withValues(alpha: 0.58),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF38BDF8).withValues(
                                  alpha: esOscuro ? 0.42 : 0.30,
                                ),
                                blurRadius: enVuelo ? 18 : 14,
                                spreadRadius: enVuelo ? 1 : -1,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Opacity(
                              opacity: opacidadIconoBolita,
                              child: Icon(
                                destinoBolita.iconoActivo,
                                size: 23,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _PintorBarraConcavaFuturista extends CustomPainter {
  const _PintorBarraConcavaFuturista({
    required this.topBarra,
    required this.centroMuescaX,
    required this.profundidadNormalizada,
    required this.colorSuperficieSuperior,
    required this.colorSuperficieInferior,
    required this.colorBordeSuperior,
    required this.colorBrilloMuesca,
    required this.colorSombra,
  });

  final double topBarra;
  final double centroMuescaX;
  final double profundidadNormalizada;
  final Color colorSuperficieSuperior;
  final Color colorSuperficieInferior;
  final Color colorBordeSuperior;
  final Color colorBrilloMuesca;
  final Color colorSombra;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const radioEsquina = 22.0;
    const anchoMedioMuesca = 42.0;
    final profundidad = 32.0 * profundidadNormalizada;

    final inicioMuesca =
        (centroMuescaX - anchoMedioMuesca).clamp(radioEsquina, w - radioEsquina);
    final finMuesca =
        (centroMuescaX + anchoMedioMuesca).clamp(radioEsquina, w - radioEsquina);

    final trazadoSuperior = Path()
      ..moveTo(0, topBarra + radioEsquina)
      ..quadraticBezierTo(0, topBarra, radioEsquina, topBarra);

    if (profundidad > 0.4) {
      trazadoSuperior
        ..lineTo(inicioMuesca, topBarra)
        ..cubicTo(
          inicioMuesca + anchoMedioMuesca * 0.46,
          topBarra,
          centroMuescaX - anchoMedioMuesca * 0.52,
          topBarra + profundidad,
          centroMuescaX,
          topBarra + profundidad,
        )
        ..cubicTo(
          centroMuescaX + anchoMedioMuesca * 0.52,
          topBarra + profundidad,
          finMuesca - anchoMedioMuesca * 0.46,
          topBarra,
          finMuesca,
          topBarra,
        );
    }

    trazadoSuperior
      ..lineTo(w - radioEsquina, topBarra)
      ..quadraticBezierTo(w, topBarra, w, topBarra + radioEsquina);

    final cuerpo = Path.from(trazadoSuperior)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    // Sombra suave superior
    canvas.drawPath(
      cuerpo.shift(const Offset(0, -3)),
      Paint()
        ..color = colorSombra
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    // Superficie con degradado vertical sutil
    final rectBarra = Rect.fromLTWH(0, topBarra, w, h - topBarra);
    canvas.drawPath(
      cuerpo,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colorSuperficieSuperior, colorSuperficieInferior],
        ).createShader(rectBarra)
        ..style = PaintingStyle.fill,
    );

    // Borde superior fino con reflejo luminoso cian centrado en la muesca activa
    final fraccionCentro = w > 0 ? (centroMuescaX / w).clamp(0.08, 0.92) : 0.5;
    final inicioBrillo = (fraccionCentro - 0.18).clamp(0.0, 1.0);
    final finBrillo = (fraccionCentro + 0.18).clamp(0.0, 1.0);

    canvas.drawPath(
      trazadoSuperior,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          stops: [0.0, inicioBrillo, fraccionCentro, finBrillo, 1.0],
          colors: [
            colorBordeSuperior,
            colorBordeSuperior,
            colorBrilloMuesca,
            colorBordeSuperior,
            colorBordeSuperior,
          ],
        ).createShader(Rect.fromLTWH(0, topBarra, w, 40))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _PintorBarraConcavaFuturista oldDelegate) {
    return oldDelegate.centroMuescaX != centroMuescaX ||
        oldDelegate.profundidadNormalizada != profundidadNormalizada ||
        oldDelegate.colorSuperficieSuperior != colorSuperficieSuperior ||
        oldDelegate.colorBordeSuperior != colorBordeSuperior;
  }
}
