import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Logo oficial animado de BusVeeret basado en fotogramas WebP transparentes
/// extraídos de `logo_nuevo.mp4`.
///
/// Precarga los 36 fotogramas en memoria con `gaplessPlayback: true` para
/// reproducir el giro 3D de manera fluida y sin tildarse ni competir con el
/// decodificador de video de fondo.
class LogoAnimadoBusveeret extends StatefulWidget {
  const LogoAnimadoBusveeret({
    super.key,
    this.tamano = 92,
    this.animado = true,
    this.duracionCiclo = const Duration(milliseconds: 3600),
  });

  static const int totalFotogramas = 36;
  static const String rutaFotogramaInicial =
      'assets/imagenes/logo_fotogramas/frame_00.webp';

  static String rutaFotograma(int indice) {
    final seguro = indice.clamp(0, totalFotogramas - 1);
    final numero = seguro.toString().padLeft(2, '0');
    return 'assets/imagenes/logo_fotogramas/frame_$numero.webp';
  }

  final double tamano;
  final bool animado;
  final Duration duracionCiclo;

  @override
  State<LogoAnimadoBusveeret> createState() => _LogoAnimadoBusveeretState();
}

class _LogoAnimadoBusveeretState extends State<LogoAnimadoBusveeret>
    with SingleTickerProviderStateMixin {
  AnimationController? _controlador;
  bool _precargado = false;

  @override
  void initState() {
    super.initState();
    if (widget.animado) {
      _controlador = AnimationController(
        vsync: this,
        duration: widget.duracionCiclo,
      )..repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precargado && widget.animado) {
      _precargado = true;
      _precargarFotogramas();
    }
  }

  void _precargarFotogramas() {
    for (var i = 0; i < LogoAnimadoBusveeret.totalFotogramas; i++) {
      final proveedor = AssetImage(LogoAnimadoBusveeret.rutaFotograma(i));
      unawaited(
        precacheImage(proveedor, context).catchError((_) {}),
      );
    }
  }

  @override
  void didUpdateWidget(covariant LogoAnimadoBusveeret oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animado && _controlador == null) {
      _controlador = AnimationController(
        vsync: this,
        duration: widget.duracionCiclo,
      )..repeat();
      if (!_precargado) {
        _precargado = true;
        _precargarFotogramas();
      }
    } else if (!widget.animado && _controlador != null) {
      _controlador?.dispose();
      _controlador = null;
    }
  }

  @override
  void dispose() {
    _controlador?.dispose();
    super.dispose();
  }

  Widget _construirImagen(String ruta) {
    return Image.asset(
      ruta,
      width: widget.tamano,
      height: widget.tamano,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => Icon(
        Icons.directions_bus_rounded,
        size: widget.tamano * 0.56,
        color: const Color(0xFF4BA3FF),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controlador = _controlador;
    if (controlador == null) {
      return SizedBox(
        width: widget.tamano,
        height: widget.tamano,
        child: _construirImagen(LogoAnimadoBusveeret.rutaFotogramaInicial),
      );
    }

    return SizedBox(
      width: widget.tamano,
      height: widget.tamano,
      child: AnimatedBuilder(
        animation: controlador,
        builder: (_, _) {
          final indice = (controlador.value *
                  LogoAnimadoBusveeret.totalFotogramas)
              .floor() %
              LogoAnimadoBusveeret.totalFotogramas;
          return _construirImagen(LogoAnimadoBusveeret.rutaFotograma(indice));
        },
      ),
    );
  }
}
