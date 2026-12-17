import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/rutas/rutas_app.dart';

/// Pantalla de bienvenida / inicio por primera vez de BusVeeret.
///
/// Reproduce el video una sola vez al entrar o recargar (sin bucle), mantiene
/// el centro del video 100 % nítido sin velo azulado, dibuja el marco luminoso
/// únicamente por el contorno (`CustomPaint` stroke) y presenta los 3 apartados
/// (**Usuario**, **Conductor**, **Empresa**) con efecto ripple + escala al clic.
class PantallaBienvenidaBusveeret extends StatefulWidget {
  const PantallaBienvenidaBusveeret({
    super.key,
    this.habilitarVideo = true,
    this.rutaVideo = 'assets/video/intro_busveeret.mp4',
  });

  final bool habilitarVideo;
  final String rutaVideo;

  @override
  State<PantallaBienvenidaBusveeret> createState() =>
      _PantallaBienvenidaBusveeretState();
}

class _PantallaBienvenidaBusveeretState
    extends State<PantallaBienvenidaBusveeret> with TickerProviderStateMixin {
  static const List<String> _rutasVideoRespaldo = [
    'assets/video/Busveeret_intro.mp4',
    'assets/video/bus_intro.mp4',
  ];

  VideoPlayerController? _controladorVideo;
  bool _videoListo = false;

  late final AnimationController _controladorEntrada;
  late final AnimationController _controladorPulso;

  late final Animation<double> _opacidadMarco;
  late final Animation<double> _opacidadIdentidad;
  late final Animation<Offset> _desplazamientoIdentidad;
  late final Animation<double> _opacidadTextos;
  late final Animation<Offset> _desplazamientoTextos;
  late final Animation<double> _opacidadBotones;
  late final Animation<Offset> _desplazamientoBotones;

  @override
  void initState() {
    super.initState();

    _controladorEntrada = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _opacidadMarco = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.0, 0.34, curve: Curves.easeOut),
    );
    _opacidadIdentidad = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.18, 0.54, curve: Curves.easeOut),
    );
    _desplazamientoIdentidad = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.18, 0.54, curve: Curves.easeOutCubic),
      ),
    );

    _opacidadTextos = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.36, 0.70, curve: Curves.easeOut),
    );
    _desplazamientoTextos = Tween<Offset>(
      begin: const Offset(0, 0.10),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.36, 0.70, curve: Curves.easeOutCubic),
      ),
    );

    _opacidadBotones = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.54, 1.0, curve: Curves.easeOut),
    );
    _desplazamientoBotones = Tween<Offset>(
      begin: const Offset(0, 0.16),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.54, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _controladorPulso = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    _controladorEntrada.forward();

    if (widget.habilitarVideo) {
      _inicializarVideoUnaVez();
    }
  }

  /// Reproduce el video de entrada **una sola vez** (sin bucle), quedando
  /// nítido en su fotograma final al terminar.
  Future<void> _inicializarVideoUnaVez() async {
    final candidatos = <String>[
      widget.rutaVideo,
      ..._rutasVideoRespaldo.where((ruta) => ruta != widget.rutaVideo),
    ];

    for (final ruta in candidatos) {
      VideoPlayerController? candidato;
      try {
        candidato = VideoPlayerController.asset(ruta);
        await candidato.initialize();
        if (!mounted) {
          await candidato.dispose();
          return;
        }
        await candidato.setLooping(false);
        await candidato.setVolume(0);
        await candidato.play();
        setState(() {
          _controladorVideo = candidato;
          _videoListo = true;
        });
        return;
      } catch (_) {
        await candidato?.dispose();
      }
    }
  }

  @override
  void dispose() {
    _controladorVideo?.dispose();
    _controladorEntrada.dispose();
    _controladorPulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF040B16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Respaldo elegante azul medianoche con luces bokeh (solo visible si no hay video)
          if (!_videoListo) const _FondoBokehMedianoche(),

          // 2. Video nítido (una sola reproducción al entrar/recargar, sin tinte encima)
          if (_videoListo && _controladorVideo != null)
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: _controladorVideo!.value.size.width == 0
                    ? 1112
                    : _controladorVideo!.value.size.width,
                height: _controladorVideo!.value.size.height == 0
                    ? 834
                    : _controladorVideo!.value.size.height,
                child: VideoPlayer(_controladorVideo!),
              ),
            ),

          // 3. Velo neutro únicamente en bordes superior e inferior (centro 100 % limpio y nítido)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.24, 0.66, 1.0],
                  colors: [
                    Colors.black.withValues(alpha: 0.58),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.72),
                  ],
                ),
              ),
            ),
          ),

          // 4. Marco luminoso dibujado SOLO en el borde (sin teñir de azul el interior)
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: FadeTransition(
                    opacity: _opacidadMarco,
                    child: AnimatedBuilder(
                      animation: _controladorPulso,
                      builder: (context, child) {
                        final pulso = Curves.easeInOut
                            .transform(_controladorPulso.value);
                        return CustomPaint(
                          foregroundPainter: _PintorMarcoLuminoso(
                            radio: 30,
                            intensidadPulso: pulso,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(30),
                            child: child,
                          ),
                        );
                      },
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          return SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: constraints.maxHeight,
                              ),
                              child: IntrinsicHeight(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    22,
                                    28,
                                    22,
                                    22,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // Identidad superior (silueta + título)
                                      FadeTransition(
                                        opacity: _opacidadIdentidad,
                                        child: SlideTransition(
                                          position: _desplazamientoIdentidad,
                                          child: Column(
                                            children: [
                                              AnimatedBuilder(
                                                animation: _controladorPulso,
                                                builder: (_, _) {
                                                  return SizedBox(
                                                    width: 148,
                                                    height: 44,
                                                    child: CustomPaint(
                                                      painter:
                                                          _PintorSiluetaBusBrillante(
                                                        intensidadPulso:
                                                            _controladorPulso
                                                                .value,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                              const SizedBox(height: 8),
                                              Text.rich(
                                                TextSpan(
                                                  children: [
                                                    TextSpan(
                                                      text: 'Bus',
                                                      style: GoogleFonts.barlow(
                                                        color: const Color(
                                                          0xFFFFFFFF,
                                                        ),
                                                        fontSize: 38,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontStyle:
                                                            FontStyle.italic,
                                                        letterSpacing: -0.5,
                                                      ),
                                                    ),
                                                    TextSpan(
                                                      text: 'Veeret',
                                                      style: GoogleFonts.barlow(
                                                        color: const Color(
                                                          0xFF4BA3FF,
                                                        ),
                                                        fontSize: 38,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontStyle:
                                                            FontStyle.italic,
                                                        letterSpacing: -0.5,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                textAlign: TextAlign.center,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                      // Eslogan, separador sutil y subtítulo
                                      FadeTransition(
                                        opacity: _opacidadTextos,
                                        child: SlideTransition(
                                          position: _desplazamientoTextos,
                                          child: Column(
                                            children: [
                                              const SizedBox(height: 6),
                                              Text(
                                                'Ubica. Sigue. Viaja.',
                                                textAlign: TextAlign.center,
                                                style: GoogleFonts.barlow(
                                                  color:
                                                      const Color(0xFFF1F5F9),
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w500,
                                                  letterSpacing: 0.25,
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              Container(
                                                width: 34,
                                                height: 2.5,
                                                decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFF59A8FF),
                                                  borderRadius:
                                                      BorderRadius.circular(2),
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              Text(
                                                'Rutas en vivo. Avisos al instante.\nTodo tu transporte en una sola app.',
                                                textAlign: TextAlign.center,
                                                style: GoogleFonts.barlow(
                                                  color:
                                                      const Color(0xFFE2E8F0),
                                                  fontSize: 14,
                                                  height: 1.45,
                                                  fontWeight: FontWeight.w400,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                      const Spacer(),
                                      const SizedBox(height: 24),

                                      // Zona inferior con los 3 apartados + pie
                                      FadeTransition(
                                        opacity: _opacidadBotones,
                                        child: SlideTransition(
                                          position: _desplazamientoBotones,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              _BotonPildoraBienvenida(
                                                etiqueta: 'Usuario',
                                                esPrimario: true,
                                                alPresionar: () => context
                                                    .go(RutasApp.acceso),
                                              ),
                                              const SizedBox(height: 10),
                                              _BotonPildoraBienvenida(
                                                etiqueta: 'Conductor',
                                                esPrimario: false,
                                                alPresionar: () => context.go(
                                                  RutasApp.accesoConductorBus,
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              _BotonPildoraBienvenida(
                                                etiqueta: 'Empresa',
                                                esPrimario: false,
                                                alPresionar: () => context.go(
                                                  RutasApp.accesoEmpresa,
                                                ),
                                              ),
                                              const SizedBox(height: 16),
                                              Wrap(
                                                alignment: WrapAlignment.center,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Text(
                                                    '¿Ya tienes cuenta? ',
                                                    style: GoogleFonts.barlow(
                                                      color: const Color(
                                                        0xFFCBD5E1,
                                                      ),
                                                      fontSize: 13.5,
                                                    ),
                                                  ),
                                                  GestureDetector(
                                                    onTap: () => context
                                                        .go(RutasApp.acceso),
                                                    behavior:
                                                        HitTestBehavior.opaque,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets
                                                              .symmetric(
                                                        vertical: 4,
                                                        horizontal: 2,
                                                      ),
                                                      child: Text(
                                                        'Inicia sesión',
                                                        style:
                                                            GoogleFonts.barlow(
                                                          color: const Color(
                                                            0xFF4BA3FF,
                                                          ),
                                                          fontSize: 13.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 14),
                                              const _IndicadoresBienvenida(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dibuja el borde luminoso únicamente como contorno (`PaintingStyle.stroke`)
/// para no teñir de azul ni opacar los colores reales del video de fondo.
class _PintorMarcoLuminoso extends CustomPainter {
  const _PintorMarcoLuminoso({
    required this.radio,
    required this.intensidadPulso,
  });

  final double radio;
  final double intensidadPulso;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radio),
    );

    // Resplandor exterior sutil SOLO en el trazo del borde
    canvas.drawRRect(
      rect,
      Paint()
        ..color = const Color(0xFF3898FF)
            .withValues(alpha: 0.18 + 0.10 * intensidadPulso)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    // Borde fino cristalino de 1.1 px
    canvas.drawRRect(
      rect,
      Paint()
        ..color = const Color(0xFFBCE3FF)
            .withValues(alpha: 0.42 + 0.16 * intensidadPulso)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _PintorMarcoLuminoso oldDelegate) =>
      oldDelegate.intensidadPulso != intensidadPulso;
}

/// Fondo azul medianoche con luces bokeh difuminadas como respaldo elegante
/// mientras carga el video o cuando el archivo aún no existe en assets.
class _FondoBokehMedianoche extends StatelessWidget {
  const _FondoBokehMedianoche();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF040B16),
            Color(0xFF0A1D37),
            Color(0xFF071528),
          ],
        ),
      ),
      child: CustomPaint(
        painter: _PintorBokehNocturno(),
      ),
    );
  }
}

class _PintorBokehNocturno extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final luces = <(Offset, double, Color)>[
      (
        Offset(size.width * 0.45, size.height * 0.14),
        size.width * 0.34,
        const Color(0xFF3898FF).withValues(alpha: 0.14),
      ),
      (
        Offset(size.width * 0.86, size.height * 0.30),
        size.width * 0.24,
        const Color(0xFF59A8FF).withValues(alpha: 0.12),
      ),
      (
        Offset(size.width * 0.14, size.height * 0.56),
        size.width * 0.22,
        const Color(0xFF4BA3FF).withValues(alpha: 0.10),
      ),
    ];

    for (final (centro, radio, color) in luces) {
      canvas.drawCircle(
        centro,
        radio,
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 42),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Silueta minimalista brillante de un bus moderno de perfil en trazo blanco/cian.
class _PintorSiluetaBusBrillante extends CustomPainter {
  const _PintorSiluetaBusBrillante({required this.intensidadPulso});

  final double intensidadPulso;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final techoYFrente = Path()
      ..moveTo(w * 0.10, h * 0.72)
      ..lineTo(w * 0.12, h * 0.34)
      ..quadraticBezierTo(w * 0.14, h * 0.18, w * 0.28, h * 0.18)
      ..lineTo(w * 0.74, h * 0.18)
      ..quadraticBezierTo(w * 0.88, h * 0.18, w * 0.92, h * 0.44)
      ..lineTo(w * 0.94, h * 0.68)
      ..quadraticBezierTo(w * 0.94, h * 0.76, w * 0.85, h * 0.76)
      ..lineTo(w * 0.78, h * 0.76);

    final chasis = Path()
      ..moveTo(w * 0.20, h * 0.76)
      ..lineTo(w * 0.66, h * 0.76);

    final ventana = Path()
      ..moveTo(w * 0.24, h * 0.44)
      ..lineTo(w * 0.84, h * 0.44);

    final pincelGlow = Paint()
      ..color = const Color(0xFF4BA3FF)
          .withValues(alpha: 0.32 + 0.18 * intensidadPulso)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    final pincelNucleo = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFF7DD3FC),
          Color(0xFFFFFFFF),
          Color(0xFF4BA3FF),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final pincelDetalle = Paint()
      ..color = const Color(0xFFBCE3FF).withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(techoYFrente, pincelGlow);
    canvas.drawPath(techoYFrente, pincelNucleo);
    canvas.drawPath(chasis, pincelGlow);
    canvas.drawPath(chasis, pincelNucleo);
    canvas.drawPath(ventana, pincelDetalle);

    for (final cx in [w * 0.26, w * 0.73]) {
      final centro = Offset(cx, h * 0.76);
      canvas.drawCircle(
        centro,
        h * 0.13,
        Paint()
          ..color = const Color(0xFFE0F2FE)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PintorSiluetaBusBrillante oldDelegate) =>
      oldDelegate.intensidadPulso != intensidadPulso;
}

/// Botón píldora simétrico con tipografía recta nítida y doble efecto al clic:
/// onda ripple (`InkWell`) + compresión táctil suave + destello de borde.
class _BotonPildoraBienvenida extends StatefulWidget {
  const _BotonPildoraBienvenida({
    required this.etiqueta,
    required this.esPrimario,
    required this.alPresionar,
  });

  final String etiqueta;
  final bool esPrimario;
  final VoidCallback alPresionar;

  @override
  State<_BotonPildoraBienvenida> createState() =>
      _BotonPildoraBienvenidaState();
}

class _BotonPildoraBienvenidaState extends State<_BotonPildoraBienvenida> {
  bool _presionado = false;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(30);

    return AnimatedScale(
      scale: _presionado ? 0.965 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 48,
        decoration: widget.esPrimario
            ? BoxDecoration(
                borderRadius: radio,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: _presionado
                      ? const [Color(0xFF3A94FF), Color(0xFF1460EA)]
                      : const [Color(0xFF2484FF), Color(0xFF0B52DE)],
                ),
                border: Border.all(
                  color: const Color(0xFF93C5FD)
                      .withValues(alpha: _presionado ? 0.80 : 0.38),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1D6FFF)
                        .withValues(alpha: _presionado ? 0.45 : 0.28),
                    blurRadius: _presionado ? 16 : 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              )
            : BoxDecoration(
                borderRadius: radio,
                color: Color.fromRGBO(
                  11,
                  26,
                  48,
                  _presionado ? 0.88 : 0.72,
                ),
                border: Border.all(
                  color: const Color(0xFF5AA9FF)
                      .withValues(alpha: _presionado ? 0.95 : 0.65),
                  width: 1,
                ),
              ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radio,
            splashColor: Colors.white.withValues(alpha: 0.22),
            highlightColor: Colors.white.withValues(alpha: 0.10),
            onHighlightChanged: (activo) {
              if (_presionado != activo) {
                setState(() => _presionado = activo);
              }
            },
            onTap: () {
              HapticFeedback.selectionClick();
              widget.alPresionar();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(width: 20),
                  Expanded(
                    child: Text(
                      widget.etiqueta,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.barlow(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.0,
                        fontStyle: FontStyle.normal,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                  AnimatedSlide(
                    offset: _presionado ? const Offset(0.18, 0) : Offset.zero,
                    duration: const Duration(milliseconds: 120),
                    child: const SizedBox(
                      width: 20,
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Indicadores inferiores de 3 puntos (primero activo en píldora azul `#2B7FFF`).
class _IndicadoresBienvenida extends StatelessWidget {
  const _IndicadoresBienvenida();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 20,
          height: 6,
          decoration: BoxDecoration(
            color: const Color(0xFF2B7FFF),
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(width: 7),
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.38),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.38),
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }
}
