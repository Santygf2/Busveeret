import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';

/// Pestaña "Rutas" del panel de flota: creación de rutas y desvíos temporales.
class SeccionRutas extends StatelessWidget {
  const SeccionRutas({
    super.key,
    required this.rutas,
    required this.procesando,
    required this.alCrear,
    required this.alAlternarDesvio,
  });

  final List<RutaBus> rutas;
  final bool procesando;
  final VoidCallback alCrear;
  final ValueChanged<RutaBus> alAlternarDesvio;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BotonAccionBusveeret(
          etiqueta: 'Crear ruta de bus',
          icono: Icons.alt_route_rounded,
          cargando: procesando,
          alPresionar: alCrear,
        ),
        const SizedBox(height: 16),
        const Divider(),
        for (var i = 0; i < rutas.length; i++) ...[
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
                    Text(rutas[i].nombre, style: tema.textTheme.titleMedium),
                    InsigniaEstado(
                      texto: rutas[i].tieneDesvioActivo
                          ? 'Desvío activo'
                          : (rutas[i].usaParadas
                                ? 'Paradas oficiales'
                                : 'Abordaje libre'),
                      tono: rutas[i].tieneDesvioActivo
                          ? TonoInsigniaEstado.pendiente
                          : TonoInsigniaEstado.informativo,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${rutas[i].origen} a ${rutas[i].destino} · ${ValidadoresFormulario.formatearCop(rutas[i].tarifaCop)} · ${rutas[i].duracionEstimadaMin} min',
                  style: tema.textTheme.bodyMedium,
                ),
                if (rutas[i].tieneDesvioActivo &&
                    rutas[i].desvioActivo != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Motivo desvío: ${rutas[i].desvioActivo!.motivo}',
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: ColoresBusveeret.turnoAmbar,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                BotonAccionBusveeret(
                  etiqueta: rutas[i].tieneDesvioActivo
                      ? 'Restaurar ruta habitual'
                      : 'Activar desvío temporal',
                  variante: VarianteBotonBusveeret.secundario,
                  cargando: procesando,
                  alPresionar: () => alAlternarDesvio(rutas[i]),
                ),
              ],
            ),
          ),
          if (i < rutas.length - 1) const Divider(),
        ],
      ],
    );
  }
}
