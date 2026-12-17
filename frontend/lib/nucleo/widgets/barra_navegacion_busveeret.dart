import 'dart:math' as math;

import 'package:flutter/services.dart';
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

/// Barra de navegación inferior personalizada de BusVeeret con:
/// - Superficie gris equilibrada (nunca blanco puro) y contraste suave a la vista.
/// - Muesca cóncava dinámica dibujada con [CustomPainter].
/// - Bolita flotante en cian BusVeeret con salto parabólico en 3 fases:
///   1) despegue y aplanado de la muesca anterior,
///   2) vuelo parabólico limpio por encima de la barra,
///   3) aterrizaje elástico formando la nueva muesca cóncava.
class BarraNavegacionBusveeret extends StatefulWidget {
  const BarraNavegacionBusveeret({
    super.key,
    required this.destinos,
    required this.indiceActual,
    required this.alSeleccionar,
    this.duracionAnimacion = const Duration(milliseconds: 500),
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
  static const double _alturaBarra = 68;
  static const double _margenSuperiorVuelo = 26;
  static const double _tamanoBolita = 50;
  static const double _alturaSaltoParabolico = 20;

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

    // Superficie gris armónica (nunca blanco puro)
    final colorSuperficie =
        esOscuro ? const Color(0xFF1A222C) : const Color(0xFFE7ECF2);
    final colorBordeSuperior =
        esOscuro ? const Color(0xFF2B3746) : const Color(0xFFCFD7E2);
    final colorSombra = esOscuro
        ? Colors.black.withValues(alpha: 0.34)
        : Colors.black.withValues(alpha: 0.09);

    final colorIconoInactivo =
        esOscuro ? const Color(0xFF8FA1B3) : const Color(0xFF5B6B7C);
    final colorEtiquetaActiva =
        esOscuro ? const Color(0xFF56CFE1) : const Color(0xFF0E7C90);

    final cantidad = widget.destinos.length;
    final alturaTotal = _alturaBarra + _margenSuperiorVuelo + paddingInferior;

    return SizedBox(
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

              // 1. Progreso horizontal suave de la bolita
              final progresoX = Curves.easeInOutCubic.transform(t);
              final xBolita = xOrigen + (xDestino - xOrigen) * progresoX;

              // 2. Trayectoria parabólica por encima del borde superior
              final enVuelo = t < 1.0 && _indiceOrigen != _indiceDestino;
              final saltoY = enVuelo
                  ? math.sin(math.pi * t) * _alturaSaltoParabolico
                  : 0.0;

              // 3. Muesca dinámica en 3 fases: aplanado -> plana -> hundimiento elástico
              double profundidadMuesca;
              double centroMuescaX;
              if (!enVuelo) {
                profundidadMuesca = 1.0;
                centroMuescaX = xDestino;
              } else if (t < 0.28) {
                final p1 = Curves.easeInOut.transform(t / 0.28);
                profundidadMuesca = 1.0 - p1;
                centroMuescaX = xOrigen;
              } else if (t <= 0.72) {
                profundidadMuesca = 0.0;
                centroMuescaX = xBolita;
              } else {
                final p3 = ((t - 0.72) / 0.28).clamp(0.0, 1.0);
                profundidadMuesca = Curves.easeOutBack.transform(p3).clamp(0.0, 1.08);
                centroMuescaX = xDestino;
              }

              // Asentamiento sutil elástico al aterrizar
              final escalaBolita = !enVuelo
                  ? 1.0
                  : (t > 0.72
                      ? 0.92 +
                          0.08 *
                              Curves.easeOutBack
                                  .transform(((t - 0.72) / 0.28).clamp(0.0, 1.0))
                      : 1.0 - 0.06 * math.sin(math.pi * t));

              final indiceIconoBolita =
                  t < 0.5 ? _indiceOrigen : _indiceDestino;
              final destinoBolita = widget.destinos[indiceIconoBolita];

              // Posición vertical en reposo: centrada dentro de la muesca cóncava
              const topReposoBolita = _margenSuperiorVuelo - 16.0;
              final topBolita = (topReposoBolita - saltoY).clamp(2.0, 40.0);

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // Fondo curvo con muesca cóncava animada
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _PintorBarraConcava(
                        topBarra: _margenSuperiorVuelo,
                        centroMuescaX: centroMuescaX,
                        profundidadNormalizada: profundidadMuesca,
                        colorSuperficie: colorSuperficie,
                        colorBordeSuperior: colorBordeSuperior,
                        colorSombra: colorSombra,
                      ),
                    ),
                  ),

                  // Íconos y etiquetas de cada apartado (espaciados con holgura)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _margenSuperiorVuelo,
                    height: _alturaBarra,
                    child: Row(
                      children: List.generate(cantidad, (indice) {
                        final destino = widget.destinos[indice];
                        final esDestinoActivo = indice == _indiceDestino;
                        // Mientras la bolita vuela, el ícono anterior reaparece en la barra
                        final ocultarIconoBase =
                            (esDestinoActivo && (!enVuelo || t >= 0.72)) ||
                                (indice == _indiceOrigen && enVuelo && t < 0.28);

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
                                  vertical: 8,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    AnimatedOpacity(
                                      duration: const Duration(milliseconds: 140),
                                      opacity: ocultarIconoBase ? 0.0 : 1.0,
                                      child: Icon(
                                        destino.iconoInactivo,
                                        size: 22,
                                        color: colorIconoInactivo,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      destino.etiqueta,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: tema.textTheme.labelMedium?.copyWith(
                                        fontSize: 11,
                                        fontWeight: esDestinoActivo
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: esDestinoActivo
                                            ? colorEtiquetaActiva
                                            : colorIconoInactivo,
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

                  // Bolita flotante en cian BusVeeret con trayectoria parabólica
                  Positioned(
                    left: xBolita - (_tamanoBolita / 2),
                    top: topBolita,
                    child: IgnorePointer(
                      child: Transform.scale(
                        scale: escalaBolita,
                        child: Container(
                          width: _tamanoBolita,
                          height: _tamanoBolita,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF34C6DC),
                                ColoresBusveeret.rutaCian,
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: ColoresBusveeret.rutaCian
                                    .withValues(alpha: esOscuro ? 0.36 : 0.28),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Icon(
                              destinoBolita.iconoActivo,
                              size: 23,
                              color: const Color(0xFFF8FAFC),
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

class _PintorBarraConcava extends CustomPainter {
  const _PintorBarraConcava({
    required this.topBarra,
    required this.centroMuescaX,
    required this.profundidadNormalizada,
    required this.colorSuperficie,
    required this.colorBordeSuperior,
    required this.colorSombra,
  });

  final double topBarra;
  final double centroMuescaX;
  final double profundidadNormalizada;
  final Color colorSuperficie;
  final Color colorBordeSuperior;
  final Color colorSombra;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const radioEsquina = 20.0;
    const anchoMedioMuesca = 40.0;
    final profundidad = 31.0 * profundidadNormalizada;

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
          inicioMuesca + anchoMedioMuesca * 0.48,
          topBarra,
          centroMuescaX - anchoMedioMuesca * 0.50,
          topBarra + profundidad,
          centroMuescaX,
          topBarra + profundidad,
        )
        ..cubicTo(
          centroMuescaX + anchoMedioMuesca * 0.50,
          topBarra + profundidad,
          finMuesca - anchoMedioMuesca * 0.48,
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
      cuerpo.shift(const Offset(0, -2)),
      Paint()
        ..color = colorSombra
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // Superficie gris de la barra
    canvas.drawPath(
      cuerpo,
      Paint()
        ..color = colorSuperficie
        ..style = PaintingStyle.fill,
    );

    // Borde superior sutil siguiendo la curva exacta
    canvas.drawPath(
      trazadoSuperior,
      Paint()
        ..color = colorBordeSuperior
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _PintorBarraConcava oldDelegate) {
    return oldDelegate.centroMuescaX != centroMuescaX ||
        oldDelegate.profundidadNormalizada != profundidadNormalizada ||
        oldDelegate.colorSuperficie != colorSuperficie ||
        oldDelegate.colorBordeSuperior != colorBordeSuperior;
  }
}
