import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../reportes_ia/modelos/modelos_reportes_ia.dart';

/// Abre la hoja inferior para elegir el tipo de anomalía en ruta.
///
/// Retorna el tipo elegido o `null` si el conductor la cerró sin elegir.
Future<TipoIncidenteConductor?> mostrarSelectorAnomalia(BuildContext context) {
  return showModalBottomSheet<TipoIncidenteConductor>(
    context: context,
    backgroundColor: ColoresBusveeret.superficieCabina,
    builder: (contextoHoja) {
      final tema = Theme.of(contextoHoja);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Reportar anomalía en ruta',
                style: tema.textTheme.titleLarge?.copyWith(
                  color: ColoresBusveeret.tintaClara,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Se publicará de inmediato para tu empresa y los pasajeros de esta ruta.',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: ColoresBusveeret.tintaClaraSecundaria,
                ),
              ),
              const SizedBox(height: 14),
              for (final tipo in TipoIncidenteConductor.values) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BotonAccionBusveeret(
                    etiqueta: tipo.etiqueta,
                    variante: VarianteBotonBusveeret.secundario,
                    alPresionar: () => Navigator.of(contextoHoja).pop(tipo),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
