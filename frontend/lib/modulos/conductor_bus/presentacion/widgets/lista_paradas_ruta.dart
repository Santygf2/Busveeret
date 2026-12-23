import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../estado/progreso_paradas.dart';

/// Paradas autorizadas en orden: las que ya pasaron, la actual y la próxima.
class ListaParadasRuta extends StatelessWidget {
  const ListaParadasRuta({
    super.key,
    required this.paradas,
    required this.trazado,
    required this.posicionBus,
  });

  /// Paradas ya ordenadas por `orden`.
  final List<ParadaBus> paradas;

  /// Trazado vigente de la ruta (habitual o de desvío).
  final List<CoordenadaGeo> trazado;
  final CoordenadaGeo posicionBus;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final progreso = ProgresoParadas.calcular(
      paradas: paradas,
      trazado: trazado,
      posicionBus: posicionBus,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: ColoresBusveeret.superficieCabina,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresBusveeret.bordeCabina),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Paradas autorizadas', style: tema.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (var i = 0; i < paradas.length; i++)
            _FilaParada(
              nombre: paradas[i].nombre,
              esActual: i == progreso.indiceActual,
              esProxima: i == progreso.indiceProxima,
              yaPaso: progreso.yaPaso(i),
            ),
        ],
      ),
    );
  }
}

class _FilaParada extends StatelessWidget {
  const _FilaParada({
    required this.nombre,
    required this.esActual,
    required this.esProxima,
    required this.yaPaso,
  });

  final String nombre;
  final bool esActual;
  final bool esProxima;
  final bool yaPaso;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (icono, color, nota) = esActual
        ? (
            Icons.location_on_rounded,
            ColoresBusveeret.operacionVerde,
            'Estás aquí',
          )
        : esProxima
        ? (
            Icons.near_me_rounded,
            ColoresBusveeret.rutaCianCabina,
            'Próxima parada',
          )
        : yaPaso
        ? (
            Icons.check_circle_outline_rounded,
            ColoresBusveeret.tintaClaraSecundaria,
            'Ya pasaste',
          )
        : (Icons.circle_outlined, ColoresBusveeret.tintaClaraSecundaria, null);

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            SizedBox(width: 20, child: Icon(icono, size: 18, color: color)),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Text(
                nombre,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: esActual || esProxima
                      ? ColoresBusveeret.tintaClara
                      : null,
                ),
              ),
            ),
            if (nota != null) ...[
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Text(
                  nota,
                  textAlign: TextAlign.end,
                  style: tema.textTheme.bodySmall?.copyWith(color: color),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
