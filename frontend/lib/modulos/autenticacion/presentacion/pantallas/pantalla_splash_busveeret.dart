import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';

/// Pantalla de bienvenida oficial de BusVeeret que reproduce el video de entrada
/// `assets/video/bus_intro.mp4` exactamente como en `BoostBusSplashScreen.kt` y
/// `SplashView.swift` (fondo negro, relación 1112:834 sin deformación).
class PantallaSplashBusveeret extends StatefulWidget {
  const PantallaSplashBusveeret({
    super.key,
    this.habilitarVideo = true,
  });

  final bool habilitarVideo;

  @override
  State<PantallaSplashBusveeret> createState() =>
      _PantallaSplashBusveeretState();
}

class _PantallaSplashBusveeretState extends State<PantallaSplashBusveeret>
    with SingleTickerProviderStateMixin {
  static const Duration _tiempoMaximoSplash = Duration(milliseconds: 6200);
  static const double _aspectRatioIntro = 1112.0 / 834.0;

  VideoPlayerController? _controladorVideo;
  late final AnimationController _controladorLogo;
  Timer? _temporizadorRespaldo;
  bool _videoListo = false;
  bool _yaNavego = false;

  @override
  void initState() {
    super.initState();
    _controladorLogo = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();

    _temporizadorRespaldo = Timer(_tiempoMaximoSplash, _avanzarAlAcceso);

    if (widget.habilitarVideo) {
      _iniciarVideo();
    }
  }

  Future<void> _iniciarVideo() async {
    try {
      final controlador = VideoPlayerController.asset(
        'assets/video/Busveeret_intro.mp4',
      );
      _controladorVideo = controlador;
      await controlador.initialize();
      if (!mounted) return;

      // En navegadores (Chrome/Safari/Edge), el autoplay solo está permitido
      // con volumen en 0 antes de la primera interacción del usuario.
      if (kIsWeb) {
        await controlador.setVolume(0);
      }

      controlador.addListener(() {
        final valor = controlador.value;
        if (valor.isInitialized &&
            !valor.isPlaying &&
            valor.duration > Duration.zero &&
            valor.position >=
                valor.duration - const Duration(milliseconds: 120)) {
          _avanzarAlAcceso();
        }
      });

      setState(() => _videoListo = true);
      await controlador.setLooping(false);
      await controlador.play();
    } catch (_) {
      // Fallback silencioso para entornos sin decodificador (ej. flutter test).
    }
  }

  void _avanzarAlAcceso() {
    if (_yaNavego || !mounted) return;
    _yaNavego = true;
    _temporizadorRespaldo?.cancel();
    context.go(RutasApp.acceso);
  }

  @override
  void dispose() {
    _temporizadorRespaldo?.cancel();
    _controladorVideo?.dispose();
    _controladorLogo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_videoListo && _controladorVideo != null)
            Center(
              child: AspectRatio(
                aspectRatio: _controladorVideo!.value.aspectRatio > 0
                    ? _controladorVideo!.value.aspectRatio
                    : _aspectRatioIntro,
                child: VideoPlayer(_controladorVideo!),
              ),
            )
          else
            FadeTransition(
              opacity: _controladorLogo,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 92,
                      height: 92,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ColoresBusveeret.superficieCabina,
                        border: Border.all(
                          color: ColoresBusveeret.rutaCianCabina
                              .withValues(alpha: 0.6),
                          width: 1.5,
                        ),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/imagenes/busveeret_logo.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.directions_bus_rounded,
                            size: 44,
                            color: ColoresBusveeret.rutaCianCabina,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'BusVeeret',
                      style: tema.textTheme.headlineMedium?.copyWith(
                        color: ColoresBusveeret.tintaClara,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TextButton(
                  onPressed: _avanzarAlAcceso,
                  style: TextButton.styleFrom(
                    foregroundColor: ColoresBusveeret.tintaClaraSecundaria,
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: const Text('Omitir'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
