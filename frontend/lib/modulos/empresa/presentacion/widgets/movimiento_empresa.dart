import 'package:material_ui/material_ui.dart';

/// Tiempos y curvas de movimiento del módulo Empresa.
///
/// Curva de salida fuerte para que la interfaz responda al instante y
/// duraciones por debajo de 300 ms, salvo el momento del letrero.
abstract final class MovimientoEmpresa {
  static const Curve salida = Cubic(0.23, 1, 0.32, 1);
  static const Duration presion = Duration(milliseconds: 140);
  static const Duration paso = Duration(milliseconds: 240);
  static const Duration momento = Duration(milliseconds: 460);

  /// `true` cuando el sistema pide reducir el movimiento.
  static bool reducido(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Devuelve [duracion] o cero si el movimiento está reducido.
  static Duration duracion(BuildContext context, Duration duracion) =>
      reducido(context) ? Duration.zero : duracion;
}

/// Envuelve un control para que se hunda levemente al presionarlo.
class PresionableEmpresa extends StatefulWidget {
  const PresionableEmpresa({super.key, required this.child});

  final Widget child;

  @override
  State<PresionableEmpresa> createState() => _PresionableEmpresaState();
}

class _PresionableEmpresaState extends State<PresionableEmpresa> {
  bool _presionado = false;

  void _cambiar(bool valor) {
    if (_presionado != valor) setState(() => _presionado = valor);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _cambiar(true),
      onPointerUp: (_) => _cambiar(false),
      onPointerCancel: (_) => _cambiar(false),
      child: AnimatedScale(
        scale: _presionado && !MovimientoEmpresa.reducido(context) ? 0.97 : 1,
        duration: MovimientoEmpresa.presion,
        curve: MovimientoEmpresa.salida,
        child: widget.child,
      ),
    );
  }
}
