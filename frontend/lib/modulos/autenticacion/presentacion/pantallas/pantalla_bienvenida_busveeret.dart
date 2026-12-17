import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/rutas/rutas_app.dart';

/// Pantalla de bienvenida / inicio por primera vez de BusVeeret.
///
/// Replica la estética de marco luminoso azul medianoche sobre video en bucle
/// (`assets/video/intro_busveeret.mp4`), con silueta brillante de bus en
/// `CustomPaint`, animaciones escalonadas y acceso directo a los 3 roles:
/// **Usuario**, **Conductor** y **Empresa**.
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
      duration: const Duration(milliseconds: 1200),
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
      begin: const Offset(0, 0.18),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.54, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _controladorPulso = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);

    _controladorEntrada.forward();

    if (widget.habilitarVideo) {
      _inicializarVideoEnBucle();
    }
  }

  Future<void> _inicializarVideoEnBucle() async {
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
        await candidato.setLooping(true);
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
          // 1. Fallback elegante azul medianoche con luces bokeh suaves
          const _FondoBokehMedianoche(),

          // 2. Video de fondo en bucle (BoxFit.cover, sin sonido)
          if (_videoListo && _controladorVideo != null)
            AnimatedOpacity(
              duration: const Duration(milliseconds: 500),
              opacity: 1.0,
              child: FittedBox(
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
            ),

          // 3. Velo degradado oscuro arriba y abajo para alto contraste
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.34, 0.62, 1.0],
                  colors: [
                    const Color(0xFF040B16).withValues(alpha: 0.84),
                    const Color(0xFF071528).withValues(alpha: 0.34),
                    const Color(0xFF071528).withValues(alpha: 0.42),
                    const Color(0xFF040B16).withValues(alpha: 0.92),
                  ],
                ),
              ),
            ),
          ),

          // 4. Marco luminoso interior con respiración sutil + contenido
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
                        return Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: const Color(0xFFBCE3FF)
                                  .withValues(alpha: 0.52 + 0.22 * pulso),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF3898FF)
                                    .withValues(alpha: 0.22 + 0.14 * pulso),
                                blurRadius: 18 + 8 * pulso,
                                spreadRadius: 0.5,
                              ),
                              BoxShadow(
                                color: const Color(0xFF1D6FFF)
                                    .withValues(alpha: 0.16 + 0.10 * pulso),
                                blurRadius: 34 + 10 * pulso,
                                spreadRadius: 1.0,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(29),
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
                                    30,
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
                                                    width: 156,
                                                    height: 48,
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
                                              const SizedBox(height: 10),
                                              Text.rich(
                                                TextSpan(
                                                  children: [
                                                    TextSpan(
                                                      text: 'Bus',
                                                      style: GoogleFonts.barlow(
                                                        color: const Color(
                                                          0xFFFFFFFF,
                                                        ),
                                                        fontSize: 40,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontStyle:
                                                            FontStyle.italic,
                                                        letterSpacing: -0.6,
                                                      ),
                                                    ),
                                                    TextSpan(
                                                      text: 'Veeret',
                                                      style: GoogleFonts.barlow(
                                                        color: const Color(
                                                          0xFF4BA3FF,
                                                        ),
                                                        fontSize: 40,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontStyle:
                                                            FontStyle.italic,
                                                        letterSpacing: -0.6,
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

                                      // Eslogan, separador luminoso y subtítulo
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
                                                  letterSpacing: 0.3,
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              Container(
                                                width: 34,
                                                height: 2.5,
                                                decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFF59A8FF),
                                                  borderRadius:
                                                      BorderRadius.circular(2),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: const Color(
                                                        0xFF59A8FF,
                                                      ).withValues(alpha: 0.65),
                                                      blurRadius: 10,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              Text(
                                                'Rutas en vivo. Avisos al instante.\nTodo tu transporte en una sola app.',
                                                textAlign: TextAlign.center,
                                                style: GoogleFonts.barlow(
                                                  color:
                                                      const Color(0xFFCBD5E1),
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
                                      const SizedBox(height: 28),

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
                                              const SizedBox(height: 18),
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
                                              const SizedBox(height: 16),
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
        const Color(0xFF3898FF).withValues(alpha: 0.16),
      ),
      (
        Offset(size.width * 0.86, size.height * 0.30),
        size.width * 0.24,
        const Color(0xFF59A8FF).withValues(alpha: 0.14),
      ),
      (
        Offset(size.width * 0.14, size.height * 0.56),
        size.width * 0.22,
        const Color(0xFF4BA3FF).withValues(alpha: 0.12),
      ),
      (
        Offset(size.width * 0.80, size.height * 0.62),
        size.width * 0.20,
        const Color(0xFFBCE3FF).withValues(alpha: 0.10),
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

    // Silueta aerodinámica del techo y frente de bus moderno
    final techoYFrente = Path()
      ..moveTo(w * 0.10, h * 0.72)
      ..lineTo(w * 0.12, h * 0.34)
      ..quadraticBezierTo(w * 0.14, h * 0.18, w * 0.28, h * 0.18)
      ..lineTo(w * 0.74, h * 0.18)
      ..quadraticBezierTo(w * 0.88, h * 0.18, w * 0.92, h * 0.44)
      ..lineTo(w * 0.94, h * 0.68)
      ..quadraticBezierTo(w * 0.94, h * 0.76, w * 0.85, h * 0.76)
      ..lineTo(w * 0.78, h * 0.76);

    // Línea inferior luminosa de chasis + paso de ruedas
    final chasis = Path()
      ..moveTo(w * 0.20, h * 0.76)
      ..lineTo(w * 0.66, h * 0.76);

    // Parabrisas y franja de ventanas estilizada
    final ventana = Path()
      ..moveTo(w * 0.24, h * 0.44)
      ..lineTo(w * 0.84, h * 0.44);

    // Resplandor exterior difuminado (respira con intensidadPulso)
    final pincelGlow = Paint()
      ..color = const Color(0xFF4BA3FF)
          .withValues(alpha: 0.42 + 0.24 * intensidadPulso)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);

    // Trazo principal blanco/cian nítido
    final pincelNucleo = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFF7DD3FC),
          Color(0xFFFFFFFF),
          Color(0xFF4BA3FF),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final pincelDetalle = Paint()
      ..color = const Color(0xFFBCE3FF).withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(techoYFrente, pincelGlow);
    canvas.drawPath(techoYFrente, pincelNucleo);
    canvas.drawPath(chasis, pincelGlow);
    canvas.drawPath(chasis, pincelNucleo);
    canvas.drawPath(ventana, pincelDetalle);

    // Dos arcos sutiles de ruedas con halo cian
    for (final cx in [w * 0.26, w * 0.73]) {
      final centro = Offset(cx, h * 0.76);
      canvas.drawCircle(
        centro,
        h * 0.13,
        Paint()
          ..color = const Color(0xFF3898FF)
              .withValues(alpha: 0.35 + 0.2 * intensidadPulso)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(
        centro,
        h * 0.13,
        Paint()
          ..color = const Color(0xFFE0F2FE)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PintorSiluetaBusBrillante oldDelegate) =>
      oldDelegate.intensidadPulso != intensidadPulso;
}

/// Botón píldora con micro-interacción táctil (escala y brillo al presionar).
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
    return GestureDetector(
      onTapDown: (_) => setState(() => _presionado = true),
      onTapCancel: () => setState(() => _presionado = false),
      onTapUp: (_) {
        setState(() => _presionado = false);
        HapticFeedback.selectionClick();
        widget.alPresionar();
      },
      child: AnimatedScale(
        scale: _presionado ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 48,
          decoration: widget.esPrimario
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF2484FF),
                      Color(0xFF0B52DE),
                    ],
                  ),
                  border: Border.all(
                    color: const Color(0xFF93C5FD)
                        .withValues(alpha: _presionado ? 0.75 : 0.42),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1D6FFF)
                          .withValues(alpha: _presionado ? 0.52 : 0.36),
                      blurRadius: _presionado ? 18 : 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                )
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  color: Color.fromRGBO(
                    11,
                    31,
                    61,
                    _presionado ? 0.88 : 0.72,
                  ),
                  border: Border.all(
                    color: const Color(0xFF5AA9FF)
                        .withValues(alpha: _presionado ? 1.0 : 0.78),
                    width: 1,
                  ),
                ),
          child: Stack(
            children: [
              // Reflejo superior sutil en el botón principal
              if (widget.esPrimario)
                Positioned(
                  top: 1,
                  left: 22,
                  right: 22,
                  height: 14,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.24),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const SizedBox(width: 22),
                    Expanded(
                      child: Text(
                        widget.etiqueta,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.barlow(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ],
                ),
              ),
            ],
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
