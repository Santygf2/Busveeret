import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';

/// Franja con el conteo de conductores en ruta, habilitados y total de flota.
class FranjaContadoresFlota extends StatelessWidget {
  const FranjaContadoresFlota({
    super.key,
    required this.tablero,
    required this.alTocarEnRuta,
    required this.alTocarHabilitados,
    required this.alTocarTotal,
  });

  final TableroFlota tablero;
  final VoidCallback alTocarEnRuta;
  final VoidCallback alTocarHabilitados;
  final VoidCallback alTocarTotal;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: tema.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: tema.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: _DatoMetrica(
              etiqueta: 'En ruta',
              valor: '${tablero.conductoresEnRuta}',
              color: ColoresBusveeret.operacionVerde,
              alTocar: alTocarEnRuta,
            ),
          ),
          Expanded(
            child: _DatoMetrica(
              etiqueta: 'Habilitados',
              valor: '${tablero.conductoresHabilitados}',
              color: tema.colorScheme.primary,
              alTocar: alTocarHabilitados,
            ),
          ),
          Expanded(
            child: _DatoMetrica(
              etiqueta: 'Total flota',
              valor: '${tablero.totalConductores}',
              color: tema.colorScheme.onSurface,
              alTocar: alTocarTotal,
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
    required this.alTocar,
  });

  final VoidCallback alTocar;

  final String etiqueta;
  final String valor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: alTocar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Column(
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
            ),
          ),
        ),
      ),
    );
  }
}
