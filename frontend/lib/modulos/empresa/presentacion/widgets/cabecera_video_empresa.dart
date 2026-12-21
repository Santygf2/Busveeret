import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../../app/tema/colores_busveeret.dart';
import 'movimiento_empresa.dart';

/// Cabecera del registro de empresa con el video `empresa_registro.mp4`.
///
/// El video se reproduce una sola vez, sin sonido, y queda quieto en su último
/// cuadro (la oficina de operaciones). Si el video no carga, se muestra un
/// fondo oscuro y la pantalla sigue funcionando igual.
class CabeceraVideoEmpresa extends StatefulWidget {
  const CabeceraVideoEmpresa({
    super.key,
    required this.alVolver,
    this.altura = 248,
  });

  static const String rutaVideo = 'assets/video/empresa_registro.mp4';

  final VoidCallback alVolver;
  final double altura;

  @override
  State<CabeceraVideoEmpresa> createState() => _CabeceraVideoEmpresaState();
}

class _CabeceraVideoEmpresaState extends State<CabeceraVideoEmpresa> {
  VideoPlayerController? _controlador;
  bool _listo = false;
  bool _iniciado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_iniciado) {
      _iniciado = true;
      _iniciarVideo(saltarAlFinal: MovimientoEmpresa.reducido(context));
    }
  }

  Future<void> _iniciarVideo({required bool saltarAlFinal}) async {
    final controlador = VideoPlayerController.asset(
      CabeceraVideoEmpresa.rutaVideo,
    );
    try {
      await controlador.initialize();
      await controlador.setVolume(0);
      if (!mounted) {
        await controlador.dispose();
        return;
      }
      if (saltarAlFinal) {
        await controlador.seekTo(controlador.value.duration);
      } else {
        await controlador.play();
      }
      if (!mounted) {
        await controlador.dispose();
        return;
      }
      setState(() {
        _controlador = controlador;
        _listo = true;
      });
    } catch (_) {
      // Sin video (pruebas, navegador sin soporte): queda el fondo oscuro.
      try {
        await controlador.dispose();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _controlador?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fondo = Theme.of(context).scaffoldBackgroundColor;
    final controlador = _controlador;

    return SizedBox(
      height: widget.altura,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  ColoresBusveeret.rutaCianFondo,
                  ColoresBusveeret.asfalto,
                ],
              ),
            ),
          ),
          if (controlador != null)
            AnimatedOpacity(
              opacity: _listo ? 1 : 0,
              duration: MovimientoEmpresa.duracion(
                context,
                const Duration(milliseconds: 400),
              ),
              curve: MovimientoEmpresa.salida,
              child: ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: controlador.value.size.width,
                    height: controlador.value.size.height,
                    child: VideoPlayer(controlador),
                  ),
                ),
              ),
            ),
          // Funde el video con el fondo de la pantalla.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.45, 1],
                colors: [
                  fondo.withValues(alpha: 0.35),
                  fondo.withValues(alpha: 0),
                  fondo,
                ],
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: SafeArea(
              child: Material(
                color: ColoresBusveeret.asfalto.withValues(alpha: 0.55),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: IconButton(
                  tooltip: 'Volver al acceso',
                  onPressed: widget.alVolver,
                  color: ColoresBusveeret.tintaClara,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
