import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';

/// Franja con el conteo de conductores en ruta, habilitados y total de flota.
class FranjaContadoresFlota extends StatelessWidget {
  const FranjaContadoresFlota({super.key, required this.tablero});

  final TableroFlota tablero;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Row(
        children: [
          Expanded(
            child: _DatoMetrica(
              etiqueta: 'En ruta',
              valor: '${tablero.conductoresEnRuta}',
              color: ColoresBusveeret.operacionVerde,
            ),
          ),
          Expanded(
            child: _DatoMetrica(
              etiqueta: 'Habilitados',
              valor: '${tablero.conductoresHabilitados}',
              color: tema.colorScheme.primary,
            ),
          ),
          Expanded(
            child: _DatoMetrica(
              etiqueta: 'Total flota',
              valor: '${tablero.totalConductores}',
              color: tema.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _DatoMetrica extends StatelessWidget {
  const _DatoMetrica({
    required this.etiqueta,
    required this.valor,
    required this.color,
  });

  final String etiqueta;
  final String valor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: tema.textTheme.bodyMedium),
        const SizedBox(height: 2),
        Text(
          valor,
          style: TipografiaBusveeret.credencialTabular(
            color: color,
            tamano: 24,
          ),
        ),
      ],
    );
  }
}
