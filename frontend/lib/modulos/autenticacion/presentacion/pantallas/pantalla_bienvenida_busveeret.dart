import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../nucleo/widgets/logo_animado_busveeret.dart';

/// Pantalla de bienvenida / inicio por primera vez de BusVeeret.
///
/// Reproduce el video `Busveeret_intro.mp4` una sola vez a pantalla completa
/// al entrar o recargar. Solo cuando el video termina de reproducirse (quedando
/// en su fotograma final), revela de manera dinámica y escalonada el marco
/// luminoso, el logo oficial, el nombre **BusVeeret**, los textos y las
/// opciones (**Usuario** y **Empresa**) en su posición final.
class PantallaBienvenidaBusveeret extends StatefulWidget {
  const PantallaBienvenidaBusveeret({
    super.key,
    this.habilitarVideo = true,
    this.rutaVideo = 'assets/video/Busveeret_intro.mp4',
  });

  final bool habilitarVideo;
  final String rutaVideo;

  @override
  State<PantallaBienvenidaBusveeret> createState() =>
      _PantallaBienvenidaBusveeretState();
}

enum _TipoTransicionBienvenida {
  ninguna,
  pasajero,
  conductorBus,
}

class _PantallaBienvenidaBusveeretState
    extends State<PantallaBienvenidaBusveeret> with TickerProviderStateMixin {
  static const int _totalFotogramasTransicion = 48;

  static String _carpetaTransicion(_TipoTransicionBienvenida tipo) {
    switch (tipo) {
      case _TipoTransicionBienvenida.pasajero:
        return 'assets/imagenes/transicion_pasajero';
      case _TipoTransicionBienvenida.conductorBus:
        return 'assets/imagenes/transicion_conductor_bus';
      case _TipoTransicionBienvenida.ninguna:
        return 'assets/imagenes/transicion_pasajero';
    }
  }

  static String _rutaFotogramaTransicion(
    _TipoTransicionBienvenida tipo,
    int indice,
  ) {
    final seguro = indice.clamp(0, _totalFotogramasTransicion - 1);
    final numero = seguro.toString().padLeft(2, '0');
    return '${_carpetaTransicion(tipo)}/frame_$numero.webp';
  }

  VideoPlayerController? _controladorVideo;
  Timer? _temporizadorRespaldoVideo;
  bool _videoListo = false;
  bool _contenidoVisible = false;
  bool _mostrandoOpcionesUsuario = false;
  _TipoTransicionBienvenida _transicionActiva =
      _TipoTransicionBienvenida.ninguna;
  bool _transicionesPrecargadas = false;

  late final AnimationController _controladorEntrada;
  late final AnimationController _controladorPulso;
  late final AnimationController _controladorTransicion;

  bool get _enTransicion =>
      _transicionActiva != _TipoTransicionBienvenida.ninguna;

  late final Animation<double> _opacidadMarco;
  late final Animation<double> _opacidadIdentidad;
  late final Animation<Offset> _desplazamientoIdentidad;
  late final Animation<double> _escalaIdentidad;
  late final Animation<double> _opacidadTextos;
  late final Animation<Offset> _desplazamientoTextos;
  late final Animation<double> _opacidadBotonUsuario;
  late final Animation<Offset> _desplazamientoBotonUsuario;
  late final Animation<double> _escalaBotonUsuario;
  late final Animation<double> _opacidadBotonEmpresa;
  late final Animation<Offset> _desplazamientoBotonEmpresa;
  late final Animation<double> _escalaBotonEmpresa;
  late final Animation<double> _opacidadPie;
  late final Animation<Offset> _desplazamientoPie;

  @override
  void initState() {
    super.initState();

    _controladorEntrada = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    );

    _opacidadMarco = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.0, 0.32, curve: Curves.easeOut),
    );

    _opacidadIdentidad = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.10, 0.48, curve: Curves.easeOut),
    );
    _desplazamientoIdentidad = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.10, 0.50, curve: Curves.easeOutCubic),
      ),
    );
    _escalaIdentidad = Tween<double>(
      begin: 0.90,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.10, 0.52, curve: Curves.easeOutBack),
      ),
    );

    _opacidadTextos = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.28, 0.64, curve: Curves.easeOut),
    );
    _desplazamientoTextos = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.28, 0.66, curve: Curves.easeOutCubic),
      ),
    );

    _opacidadBotonUsuario = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.44, 0.80, curve: Curves.easeOut),
    );
    _desplazamientoBotonUsuario = Tween<Offset>(
      begin: const Offset(0, 0.28),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.44, 0.82, curve: Curves.easeOutCubic),
      ),
    );
    _escalaBotonUsuario = Tween<double>(
      begin: 0.94,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.44, 0.84, curve: Curves.easeOutBack),
      ),
    );

    _opacidadBotonEmpresa = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.56, 0.90, curve: Curves.easeOut),
    );
    _desplazamientoBotonEmpresa = Tween<Offset>(
      begin: const Offset(0, 0.28),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.56, 0.92, curve: Curves.easeOutCubic),
      ),
    );
    _escalaBotonEmpresa = Tween<double>(
      begin: 0.94,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.56, 0.94, curve: Curves.easeOutBack),
      ),
    );

    _opacidadPie = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.68, 1.0, curve: Curves.easeOut),
    );
    _desplazamientoPie = Tween<Offset>(
      begin: const Offset(0, 0.20),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.68, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _controladorPulso = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    _controladorTransicion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..addStatusListener((estado) {
        if (estado == AnimationStatus.completed && mounted) {
          switch (_transicionActiva) {
            case _TipoTransicionBienvenida.pasajero:
              context.go(RutasApp.registroPasajero);
            case _TipoTransicionBienvenida.conductorBus:
              context.go(RutasApp.accesoConductorBus);
            case _TipoTransicionBienvenida.ninguna:
              break;
          }
        }
      });

    if (widget.habilitarVideo) {
      _inicializarVideoUnaVez();
    } else {
      _revelarContenidoBienvenida();
    }
  }

  /// Precarga en segundo plano los fotogramas WebP de las transiciones
  /// (`pasajeros_registro.mp4` y `conductor_bus_registro.mp4`) para que la
  /// cámara continúe sin pausa ni parpadeo al elegir el perfil.
  void _precargarTransiciones() {
    if (_transicionesPrecargadas || !mounted) return;
    _transicionesPrecargadas = true;
    for (final tipo in const [
      _TipoTransicionBienvenida.pasajero,
      _TipoTransicionBienvenida.conductorBus,
    ]) {
      for (var i = 0; i < _totalFotogramasTransicion; i++) {
        final proveedor = AssetImage(_rutaFotogramaTransicion(tipo, i));
        unawaited(precacheImage(proveedor, context).catchError((_) {}));
      }
    }
  }

  /// Dispara la transición cinematográfica continua ("un solo mundo") desde el
  /// fotograma final de `Busveeret_intro.mp4` hacia la escena del perfil elegido.
  void _iniciarTransicion(_TipoTransicionBienvenida tipo) {
    if (_enTransicion || tipo == _TipoTransicionBienvenida.ninguna) return;
    HapticFeedback.selectionClick();
    setState(() {
      _transicionActiva = tipo;
    });
    _controladorTransicion.forward(from: 0.0);
  }

  /// Revela de manera dinámica el título, textos y botones de bienvenida una
  /// vez finalizada la reproducción del video (o de inmediato si no hay video).
  void _revelarContenidoBienvenida() {
    if (!mounted || _contenidoVisible) return;
    _temporizadorRespaldoVideo?.cancel();
    _controladorVideo?.removeListener(_alActualizarVideo);
    setState(() {
      _contenidoVisible = true;
    });
    _controladorEntrada.forward(from: 0.0);
    _precargarTransiciones();
  }

  /// Escucha el avance del video y dispara la aparición dinámica justo cuando
  /// concluye la reproducción.
  void _alActualizarVideo() {
    final controlador = _controladorVideo;
    if (controlador == null || _contenidoVisible) return;

    final valor = controlador.value;
    if (!valor.isInitialized) return;

    final duracion = valor.duration;
    if (duracion <= Duration.zero) return;

    final casiAlFinal =
        valor.position >= duracion - const Duration(milliseconds: 140);
    final detenidoAlFinal = !valor.isPlaying &&
        valor.position > Duration.zero &&
        valor.position >= duracion - const Duration(milliseconds: 300);

    if (valor.isCompleted || casiAlFinal || detenidoAlFinal) {
      _revelarContenidoBienvenida();
    }
  }

  /// Reproduce únicamente el video configurado (`assets/video/Busveeret_intro.mp4`)
  /// **una sola vez** (sin bucle), quedando nítido en su fotograma final al
  /// terminar para revelar la bienvenida.
  Future<void> _inicializarVideoUnaVez() async {
    VideoPlayerController? candidato;
    try {
      candidato = VideoPlayerController.asset(widget.rutaVideo);
      await candidato.initialize().timeout(const Duration(seconds: 8));
      if (!mounted) {
        unawaited(candidato.dispose().catchError((_) {}));
        return;
      }
      await candidato.setLooping(false);
      await candidato.setVolume(0);
      candidato.addListener(_alActualizarVideo);
      setState(() {
        _controladorVideo = candidato;
        _videoListo = true;
      });
      await candidato.play();

      final duracion = candidato.value.duration;
      if (duracion > Duration.zero) {
        _temporizadorRespaldoVideo?.cancel();
        _temporizadorRespaldoVideo = Timer(
          duracion + const Duration(milliseconds: 350),
          _revelarContenidoBienvenida,
        );
      } else {
        _revelarContenidoBienvenida();
      }
      return;
    } catch (_) {
      if (candidato != null) {
        unawaited(candidato.dispose().catchError((_) {}));
      }
    }

    // Si el video no pudo inicializarse (por ejemplo en pruebas), muestra el
    // contenido inmediatamente sobre el fondo bokeh sin recurrir a otro video.
    _revelarContenidoBienvenida();
  }

  @override
  void dispose() {
    _temporizadorRespaldoVideo?.cancel();
    _controladorVideo?.removeListener(_alActualizarVideo);
    _controladorVideo?.dispose();
    _controladorEntrada.dispose();
    _controladorPulso.dispose();
    _controladorTransicion.dispose();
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
                    ? 1080
                    : _controladorVideo!.value.size.width,
                height: _controladorVideo!.value.size.height == 0
                    ? 1920
                    : _controladorVideo!.value.size.height,
                child: VideoPlayer(_controladorVideo!),
              ),
            ),

          // 2b. Transición continua en fotogramas WebP que enlaza pixel a pixel
          // con el fotograma final de `Busveeret_intro.mp4` según el perfil.
          if (_enTransicion)
            AnimatedBuilder(
              animation: _controladorTransicion,
              builder: (_, _) {
                final indice = (_controladorTransicion.value *
                        (_totalFotogramasTransicion - 1))
                    .round()
                    .clamp(0, _totalFotogramasTransicion - 1);
                return Image.asset(
                  _rutaFotogramaTransicion(_transicionActiva, indice),
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                );
              },
            ),

          // 3. Velo neutro únicamente en bordes superior e inferior
          // (aparece suavemente cuando termina el video y se disuelve al transicionar)
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: (_contenidoVisible && !_enTransicion) ? 1.0 : 0.0,
              duration: Duration(
                milliseconds: _enTransicion ? 220 : 520,
              ),
              curve: Curves.easeOut,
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
          ),

          // 4. Marco luminoso + identidad + botones (se revelan dinámicamente al terminar el video
          // y se disuelven limpiamente cuando inicia la transición continua)
          IgnorePointer(
            ignoring: !_contenidoVisible || _enTransicion,
            child: AnimatedOpacity(
              opacity: _enTransicion ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: SafeArea(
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
                                        // Identidad superior (logo oficial + título BusVeeret)
                                        FadeTransition(
                                          opacity: _opacidadIdentidad,
                                          child: SlideTransition(
                                            position: _desplazamientoIdentidad,
                                            child: ScaleTransition(
                                              scale: _escalaIdentidad,
                                              child: Column(
                                                children: [
                                                  AnimatedBuilder(
                                                    animation:
                                                        _controladorPulso,
                                                    builder: (_, child) {
                                                      final pulso = Curves
                                                          .easeInOut
                                                          .transform(
                                                        _controladorPulso.value,
                                                      );
                                                      return Container(
                                                        height: 92,
                                                        decoration:
                                                            BoxDecoration(
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: const Color(
                                                                0xFF28D6C8,
                                                              ).withValues(
                                                                alpha: 0.14 +
                                                                    0.10 *
                                                                        pulso,
                                                              ),
                                                              blurRadius: 26,
                                                              spreadRadius: -6,
                                                            ),
                                                          ],
                                                        ),
                                                        child: child,
                                                      );
                                                    },
                                                    child:
                                                        const LogoAnimadoBusveeret(
                                                      tamano: 92,
                                                      animado: true,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Text.rich(
                                                    TextSpan(
                                                      children: [
                                                        TextSpan(
                                                          text: 'Bus',
                                                          style: GoogleFonts
                                                              .barlow(
                                                            color: const Color(
                                                              0xFFFFFFFF,
                                                            ),
                                                            fontSize: 38,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            fontStyle:
                                                                FontStyle
                                                                    .italic,
                                                            letterSpacing: -0.5,
                                                          ),
                                                        ),
                                                        TextSpan(
                                                          text: 'Veeret',
                                                          style: GoogleFonts
                                                              .barlow(
                                                            color: const Color(
                                                              0xFF4BA3FF,
                                                            ),
                                                            fontSize: 38,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            fontStyle:
                                                                FontStyle
                                                                    .italic,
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
                                        ),

                                        // Eslogan, separador sutil y subtítulo
                                        // (se ocultan al mostrar el selector de perfiles para centrarlo en toda la mitad)
                                        if (!_mostrandoOpcionesUsuario)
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
                                                      color: const Color(
                                                        0xFFF1F5F9,
                                                      ),
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      letterSpacing: 0.25,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 12),
                                                  Container(
                                                    width: 34,
                                                    height: 2.5,
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFF59A8FF,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        2,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 12),
                                                  Text(
                                                    'Rutas en vivo. Avisos al instante.\nTodo tu transporte en una sola app.',
                                                    textAlign: TextAlign.center,
                                                    style: GoogleFonts.barlow(
                                                      color: const Color(
                                                        0xFFE2E8F0,
                                                      ),
                                                      fontSize: 14,
                                                      height: 1.45,
                                                      fontWeight:
                                                          FontWeight.w400,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),

                                        const Spacer(),
                                        SizedBox(
                                          height: _mostrandoOpcionesUsuario
                                              ? 16
                                              : 24,
                                        ),

                                        // Zona de acciones: 2 apartados abajo (Usuario / Empresa)
                                        // o panel semitransparente de perfiles centrado en toda la mitad
                                        AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 300,
                                          ),
                                          switchInCurve: Curves.easeOutCubic,
                                          switchOutCurve: Curves.easeInCubic,
                                          transitionBuilder:
                                              (child, animacion) {
                                            return FadeTransition(
                                              opacity: animacion,
                                              child: ScaleTransition(
                                                scale: Tween<double>(
                                                  begin: 0.96,
                                                  end: 1.0,
                                                ).animate(animacion),
                                                child: child,
                                              ),
                                            );
                                          },
                                          child: _mostrandoOpcionesUsuario
                                              ? _RecuadroOpcionesUsuario(
                                                  key: const ValueKey(
                                                    'opciones-usuario',
                                                  ),
                                                  alVolver: () => setState(
                                                    () =>
                                                        _mostrandoOpcionesUsuario =
                                                            false,
                                                  ),
                                                  alElegirConductorBus: () =>
                                                      _iniciarTransicion(
                                                    _TipoTransicionBienvenida
                                                        .conductorBus,
                                                  ),
                                                  alElegirConductorParticular:
                                                      () => context.go(
                                                    RutasApp.acceso,
                                                  ),
                                                  alElegirPasajero: () =>
                                                      _iniciarTransicion(
                                                    _TipoTransicionBienvenida
                                                        .pasajero,
                                                  ),
                                                )
                                              : Column(
                                                  key: const ValueKey(
                                                    'botones-principales',
                                                  ),
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    FadeTransition(
                                                      opacity:
                                                          _opacidadBotonUsuario,
                                                      child: SlideTransition(
                                                        position:
                                                            _desplazamientoBotonUsuario,
                                                        child: ScaleTransition(
                                                          scale:
                                                              _escalaBotonUsuario,
                                                          child:
                                                              _BotonPildoraBienvenida(
                                                            etiqueta: 'Usuario',
                                                            esPrimario: true,
                                                            alPresionar: () =>
                                                                setState(
                                                              () =>
                                                                  _mostrandoOpcionesUsuario =
                                                                      true,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(
                                                      height: 12,
                                                    ),
                                                    FadeTransition(
                                                      opacity:
                                                          _opacidadBotonEmpresa,
                                                      child: SlideTransition(
                                                        position:
                                                            _desplazamientoBotonEmpresa,
                                                        child: ScaleTransition(
                                                          scale:
                                                              _escalaBotonEmpresa,
                                                          child:
                                                              _BotonPildoraBienvenida(
                                                            etiqueta: 'Empresa',
                                                            esPrimario: false,
                                                            alPresionar: () =>
                                                                context.go(
                                                              RutasApp
                                                                  .accesoEmpresa,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(
                                                      height: 18,
                                                    ),
                                                    FadeTransition(
                                                      opacity: _opacidadPie,
                                                      child: SlideTransition(
                                                        position:
                                                            _desplazamientoPie,
                                                        child: Wrap(
                                                          alignment:
                                                              WrapAlignment
                                                                  .center,
                                                          crossAxisAlignment:
                                                              WrapCrossAlignment
                                                                  .center,
                                                          children: [
                                                            Text(
                                                              '¿Ya tienes cuenta? ',
                                                              style: GoogleFonts
                                                                  .barlow(
                                                                color:
                                                                    const Color(
                                                                  0xFFCBD5E1,
                                                                ),
                                                                fontSize: 13.5,
                                                              ),
                                                            ),
                                                            GestureDetector(
                                                              onTap: () =>
                                                                  context.go(
                                                                RutasApp.acceso,
                                                              ),
                                                              behavior:
                                                                  HitTestBehavior
                                                                      .opaque,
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
                                                                      GoogleFonts
                                                                          .barlow(
                                                                    color:
                                                                        const Color(
                                                                      0xFF4BA3FF,
                                                                    ),
                                                                    fontSize:
                                                                        13.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),

                                        if (_mostrandoOpcionesUsuario) ...[
                                          const SizedBox(height: 16),
                                          const Spacer(flex: 2),
                                        ] else
                                          const SizedBox(height: 14),

                                        FadeTransition(
                                          opacity: _opacidadPie,
                                          child: _IndicadoresBienvenida(
                                            indiceActivo:
                                                _mostrandoOpcionesUsuario
                                                    ? 1
                                                    : 0,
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

/// Recuadro semitransparente tipo cristal sobre el video estático de fondo
/// con las 3 opciones al entrar como Usuario:
/// **Conductor bus**, **Conductor particular** y **Pasajero**.
class _RecuadroOpcionesUsuario extends StatelessWidget {
  const _RecuadroOpcionesUsuario({
    super.key,
    required this.alVolver,
    required this.alElegirConductorBus,
    required this.alElegirConductorParticular,
    required this.alElegirPasajero,
  });

  final VoidCallback alVolver;
  final VoidCallback alElegirConductorBus;
  final VoidCallback alElegirConductorParticular;
  final VoidCallback alElegirPasajero;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            color: const Color(0xFF071528).withValues(alpha: 0.62),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: const Color(0xFFBCE3FF).withValues(alpha: 0.34),
              width: 1.1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      alVolver();
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.arrow_back_rounded,
                            color: Color(0xFF93C5FD),
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Volver',
                            style: GoogleFonts.barlow(
                              color: const Color(0xFF93C5FD),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '¿Cómo deseas ingresar?',
                      textAlign: TextAlign.right,
                      style: GoogleFonts.barlow(
                        color: const Color(0xFFF1F5F9),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _OpcionPerfilTransluscido(
                titulo: 'Pasajero',
                subtitulo: 'Ubica buses y pide viajes particulares',
                icono: Icons.person_outline_rounded,
                destacado: true,
                alPresionar: alElegirPasajero,
              ),
              const SizedBox(height: 10),
              _OpcionPerfilTransluscido(
                titulo: 'Conductor bus',
                subtitulo: 'Ingresa con cédula y código de empresa',
                icono: Icons.directions_bus_outlined,
                alPresionar: alElegirConductorBus,
              ),
              const SizedBox(height: 10),
              _OpcionPerfilTransluscido(
                titulo: 'Conductor particular',
                subtitulo: 'Comparte trayectos en tu vehículo',
                icono: Icons.directions_car_outlined,
                alPresionar: alElegirConductorParticular,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpcionPerfilTransluscido extends StatefulWidget {
  const _OpcionPerfilTransluscido({
    required this.titulo,
    required this.subtitulo,
    required this.icono,
    required this.alPresionar,
    this.destacado = false,
  });

  final String titulo;
  final String subtitulo;
  final IconData icono;
  final VoidCallback alPresionar;
  final bool destacado;

  @override
  State<_OpcionPerfilTransluscido> createState() =>
      _OpcionPerfilTransluscidoState();
}

class _OpcionPerfilTransluscidoState extends State<_OpcionPerfilTransluscido> {
  bool _presionado = false;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(18);
    return AnimatedScale(
      scale: _presionado ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 100),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          borderRadius: radio,
          color: widget.destacado
              ? const Color(0xFF1D6FFF)
                  .withValues(alpha: _presionado ? 0.42 : 0.28)
              : const Color(0xFF0E2342)
                  .withValues(alpha: _presionado ? 0.78 : 0.56),
          border: Border.all(
            color: widget.destacado
                ? const Color(0xFF60A5FA)
                    .withValues(alpha: _presionado ? 1.0 : 0.72)
                : const Color(0xFF5AA9FF)
                    .withValues(alpha: _presionado ? 0.85 : 0.40),
            width: 1,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radio,
            splashColor: Colors.white.withValues(alpha: 0.20),
            highlightColor: Colors.white.withValues(alpha: 0.08),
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF4BA3FF).withValues(alpha: 0.18),
                    ),
                    child: Icon(
                      widget.icono,
                      color: const Color(0xFFE0F2FE),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.titulo,
                          style: GoogleFonts.barlow(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subtitulo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.barlow(
                            color: const Color(0xFFCBD5E1),
                            fontSize: 12.5,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedSlide(
                    offset: _presionado ? const Offset(0.18, 0) : Offset.zero,
                    duration: const Duration(milliseconds: 120),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      color: Color(0xFFBAE6FD),
                      size: 18,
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

/// Indicadores inferiores de 3 puntos.
class _IndicadoresBienvenida extends StatelessWidget {
  const _IndicadoresBienvenida({this.indiceActivo = 0});

  final int indiceActivo;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (i) {
        final activo = i == indiceActivo;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(horizontal: 3.5),
          width: activo ? 20 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: activo
                ? const Color(0xFF2B7FFF)
                : Colors.white.withValues(alpha: 0.38),
            borderRadius: BorderRadius.circular(6),
          ),
        );
      }),
    );
  }
}
