import 'package:material_ui/material_ui.dart';

import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';

/// Pestaña "Conductores" del panel de flota: registro y listado de conductores.
class SeccionConductores extends StatelessWidget {
  const SeccionConductores({
    super.key,
    required this.conductores,
    required this.procesando,
    required this.alRegistrar,
    required this.alDesactivar,
  });

  final List<ConductorBus> conductores;
  final bool procesando;
  final VoidCallback alRegistrar;
  final ValueChanged<ConductorBus> alDesactivar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BotonAccionBusveeret(
          etiqueta: 'Registrar conductor',
          icono: Icons.person_add_alt_1_rounded,
          cargando: procesando,
          alPresionar: alRegistrar,
        ),
        const SizedBox(height: 16),
        const Divider(),
        for (var i = 0; i < conductores.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      conductores[i].nombre,
                      style: tema.textTheme.titleMedium,
                    ),
                    InsigniaEstado(
                      texto: conductores[i].activo ? 'Activo' : 'Inactivo',
                      tono: conductores[i].activo
                          ? TonoInsigniaEstado.activo
                          : TonoInsigniaEstado.alerta,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'C.C. ${conductores[i].cedula} · Turno ${conductores[i].horariosTurno.map((t) => t.etiqueta).join(', ')}',
                  style: tema.textTheme.bodyMedium,
                ),
                if (conductores[i].activo) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: procesando
                          ? null
                          : () => alDesactivar(conductores[i]),
                      child: const Text('Desactivar conductor'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (i < conductores.length - 1) const Divider(),
        ],
      ],
    );
  }
}
