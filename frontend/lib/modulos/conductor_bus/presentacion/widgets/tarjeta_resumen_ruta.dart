import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../estado/controlador_cabina_conductor.dart';
import 'indicador_fin_turno.dart';

/// Resumen del recorrido que el conductor acaba de finalizar.
class TarjetaResumenRuta extends StatelessWidget {
  const TarjetaResumenRuta({
    super.key,
    required this.resumen,
    required this.alCerrar,
  });

  final ResumenRuta resumen;
  final VoidCallback alCerrar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 14),
        decoration: BoxDecoration(
          color: ColoresBusveeret.operacionVerde.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ColoresBusveeret.operacionVerde),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Resumen del recorrido',
                    style: tema.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: alCerrar,
                  tooltip: 'Cerrar resumen',
                  icon: const Icon(Icons.close_rounded),
                  color: ColoresBusveeret.tintaClaraSecundaria,
                ),
              ],
            ),
            Text(
              'Terminaste ${resumen.nombreRuta}.',
              style: tema.textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            _Dato(
              titulo: 'Duración',
              valor: IndicadorFinTurno.formatearRestante(resumen.duracion),
            ),
            _Dato(
              titulo: 'Ubicaciones enviadas',
              valor: '${resumen.ubicacionesEnviadas}',
            ),
            _Dato(
              titulo: 'Anomalías reportadas',
              valor: '${resumen.anomaliasReportadas}',
            ),
            if (resumen.conteoParcial)
              Text(
                'Ubicaciones y anomalías contadas desde que abriste la cabina.',
                style: tema.textTheme.bodySmall?.copyWith(
                  color: ColoresBusveeret.tintaClaraSecundaria,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.titulo, required this.valor});

  final String titulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 6),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(titulo, style: tema.textTheme.bodyMedium),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: Text(
                valor,
                textAlign: TextAlign.end,
                style: tema.textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
