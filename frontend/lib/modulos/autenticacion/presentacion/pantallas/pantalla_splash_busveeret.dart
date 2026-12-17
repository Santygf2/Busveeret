import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';

/// Pantalla de bienvenida oficial de BusVeeret que reproduce el video de entrada
/// `assets/video/bus_intro.mp4` (paridad con `BoostBusSplashScreen.kt` y `SplashView.swift`).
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
  static const Duration _tiempoMaximoSplash = Duration(milliseconds: 6000);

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
      duration: const Duration(milliseconds: 900),
    )..forward();

    _temporizadorRespaldo = Timer(_tiempoMaximoSplash, _avanzarAlAcceso);

    if (widget.habilitarVideo) {
      _iniciarVideo();
    }
  }

  Future<void> _iniciarVideo() async {
    try {
      final controlador = VideoPlayerController.asset(
        'assets/video/bus_intro.mp4',
      );
      _controladorVideo = controlador;
      await controlador.initialize();
      if (!mounted) return;

      controlador.addListener(() {
        final valor = controlador.value;
        if (valor.isInitialized &&
            !valor.isPlaying &&
            valor.duration > Duration.zero &&
            valor.position >= valor.duration - const Duration(milliseconds: 120)) {
          _avanzarAlAcceso();
        }
      });

      setState(() => _videoListo = true);
      await controlador.setLooping(false);
      await controlador.play();
    } catch (_) {
      // Si la plataforma o el entorno de pruebas no tiene códec de video,
      // mantiene el logo animado y navega al finalizar el temporizador.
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
      backgroundColor: ColoresBusveeret.asfalto,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_videoListo && _controladorVideo != null)
            Center(
              child: FittedBox(
                fit: BoxFit.cover,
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
            )
          else
            FadeTransition(
              opacity: _controladorLogo,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.90, end: 1.0).animate(
                  CurvedAnimation(
                    parent: _controladorLogo,
                    curve: Curves.easeOutCubic,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 112,
                        height: 112,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ColoresBusveeret.superficieCabina,
                          border: Border.all(
                            color: ColoresBusveeret.rutaCianCabina,
                            width: 2.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: ColoresBusveeret.rutaCianCabina
                                  .withValues(alpha: 0.30),
                              blurRadius: 28,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/imagenes/busveeret_logo.png',
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.directions_bus_rounded,
                              size: 52,
                              color: ColoresBusveeret.rutaCianCabina,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'BusVeeret',
                        style: tema.textTheme.displayMedium?.copyWith(
                          color: ColoresBusveeret.tintaClara,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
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
                    foregroundColor: ColoresBusveeret.tintaClara,
                    backgroundColor:
                        ColoresBusveeret.asfalto.withValues(alpha: 0.55),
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
