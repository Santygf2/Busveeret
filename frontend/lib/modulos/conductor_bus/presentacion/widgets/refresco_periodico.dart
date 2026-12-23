import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Vuelve a construir su contenido cada [intervalo], para textos que dependen
/// de la hora (turno, tiempo en ruta) sin que el conductor toque la pantalla.
class RefrescoPeriodico extends StatefulWidget {
  const RefrescoPeriodico({
    super.key,
    required this.constructor,
    this.intervalo = const Duration(seconds: 15),
  });

  final WidgetBuilder constructor;
  final Duration intervalo;

  @override
  State<RefrescoPeriodico> createState() => _RefrescoPeriodicoState();
}

class _RefrescoPeriodicoState extends State<RefrescoPeriodico> {
  late final Timer _temporizador;

  @override
  void initState() {
    super.initState();
    _temporizador = Timer.periodic(widget.intervalo, (_) => setState(() {}));
  }

  @override
  void dispose() {
    _temporizador.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.constructor(context);
}
