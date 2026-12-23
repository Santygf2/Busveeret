import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';

/// Minutos antes del fin de turno en los que el indicador pasa a modo de aviso.
const int minutosAvisoFinTurno = 20;

/// Muestra cuánto falta para que termine el turno del conductor y avisa cuando
/// está por acabarse o ya terminó. Se refresca solo cada 30 segundos.
class IndicadorFinTurno extends StatefulWidget {
  const IndicadorFinTurno({
    super.key,
    required this.finTurno,
    required this.obtenerAhora,
  });

  final DateTime finTurno;

  /// Reloj inyectable (la pantalla lo pasa para pruebas deterministas).
  final DateTime Function() obtenerAhora;

  /// Texto legible del tiempo restante, por ejemplo `2 h 15 min` o `8 min`.
  static String formatearRestante(Duration restante) {
    if (restante.inMinutes < 1) return 'menos de 1 min';
    final horas = restante.inHours;
    final minutos = restante.inMinutes.remainder(60);
    if (horas == 0) return '$minutos min';
    return minutos == 0 ? '$horas h' : '$horas h $minutos min';
  }

  @override
  State<IndicadorFinTurno> createState() => _IndicadorFinTurnoState();
}

class _IndicadorFinTurnoState extends State<IndicadorFinTurno> {
  Timer? _temporizador;

  @override
  void initState() {
    super.initState();
    _temporizador = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final restante = widget.finTurno.difference(widget.obtenerAhora());
    final terminado = restante.isNegative || restante == Duration.zero;
    final porTerminar = !terminado && restante.inMinutes < minutosAvisoFinTurno;

    final Color colorAcento;
    final String titulo;
    final String valor;
    final String? detalle;
    if (terminado) {
      colorAcento = ColoresBusveeret.alertaRojaCabina;
      titulo = 'Turno terminado';
      valor = 'Finaliza la ruta';
      detalle = 'Tu horario ya acabó. Cierra el recorrido al llegar.';
    } else if (porTerminar) {
      colorAcento = ColoresBusveeret.turnoAmbarCabina;
      titulo = 'Tu turno está por terminar';
      valor = IndicadorFinTurno.formatearRestante(restante);
      detalle = 'Prepárate para finalizar la ruta.';
    } else {
      colorAcento = ColoresBusveeret.bordeCabina;
      titulo = 'Fin de turno en';
      valor = IndicadorFinTurno.formatearRestante(restante);
      detalle = null;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: terminado || porTerminar
            ? colorAcento.withValues(alpha: 0.14)
            : ColoresBusveeret.superficieCabina,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorAcento),
      ),
      child: Row(
        children: [
          Icon(
            terminado || porTerminar
                ? Icons.timer_off_outlined
                : Icons.schedule_rounded,
            color: terminado || porTerminar
                ? colorAcento
                : ColoresBusveeret.tintaClaraSecundaria,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: tema.textTheme.bodyMedium),
                Text(
                  valor,
                  style: TipografiaBusveeret.credencialTabular(
                    color: ColoresBusveeret.tintaClara,
                    tamano: 20,
                  ),
                ),
                if (detalle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    detalle,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: ColoresBusveeret.tintaClaraSecundaria,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
