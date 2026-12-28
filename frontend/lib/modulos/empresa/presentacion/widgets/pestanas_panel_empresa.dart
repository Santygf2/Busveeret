import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import 'movimiento_empresa.dart';

/// Pestaña de [PestanasPanelEmpresa].
class PestanaPanelEmpresa<T> {
  const PestanaPanelEmpresa({required this.valor, required this.etiqueta});

  final T valor;
  final String etiqueta;
}

/// Pestañas del panel de Empresa con el aspecto de la barra segmentada de la
/// app, pero con áreas táctiles de 48 px y la pestaña activa anunciada a los
/// lectores de pantalla. La pastilla activa se desliza a la nueva pestaña.
class PestanasPanelEmpresa<T> extends StatelessWidget {
  const PestanasPanelEmpresa({
    super.key,
    required this.pestanas,
    required this.seleccionada,
    required this.alSeleccionar,
  });

  static const double altoMinimo = 48;

  final List<PestanaPanelEmpresa<T>> pestanas;
  final T seleccionada;
  final ValueChanged<T> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esOscuro = tema.brightness == Brightness.dark;
    final indice = pestanas
        .indexWhere((p) => p.valor == seleccionada)
        .clamp(0, pestanas.length - 1);
    final textoActivo = esOscuro
        ? ColoresBusveeret.tintaClara
        : ColoresBusveeret.tinta;
    final textoInactivo = esOscuro
        ? ColoresBusveeret.tintaClaraSecundaria
        : ColoresBusveeret.tintaSecundaria;
    final duracion = MovimientoEmpresa.duracion(
      context,
      MovimientoEmpresa.paso,
    );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: esOscuro ? const Color(0xFF10161D) : const Color(0xFFE9EEF3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: tema.colorScheme.outline.withValues(alpha: 0.65),
        ),
      ),
      child: Stack(
        children: [
          // Pastilla activa: una sola pieza que se desliza.
          Positioned.fill(
            child: AnimatedAlign(
              duration: duracion,
              curve: MovimientoEmpresa.salida,
              alignment: Alignment(
                pestanas.length == 1
                    ? 0
                    : -1 + 2 * indice / (pestanas.length - 1),
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / pestanas.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: esOscuro
                        ? ColoresBusveeret.superficieVariante
                        : ColoresBusveeret.superficieClara,
                    borderRadius: BorderRadius.circular(10),
                    border: esOscuro
                        ? Border.all(
                            color: ColoresBusveeret.rutaCianCabina.withValues(
                              alpha: 0.35,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final pestana in pestanas)
                Expanded(
                  child: _Pestana(
                    etiqueta: pestana.etiqueta,
                    activa: pestana.valor == seleccionada,
                    colorActivo: textoActivo,
                    colorInactivo: textoInactivo,
                    alTocar: () => alSeleccionar(pestana.valor),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pestana extends StatelessWidget {
  const _Pestana({
    required this.etiqueta,
    required this.activa,
    required this.colorActivo,
    required this.colorInactivo,
    required this.alTocar,
  });

  final String etiqueta;
  final bool activa;
  final Color colorActivo;
  final Color colorInactivo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme.labelMedium;
    return Semantics(
      button: true,
      selected: activa,
      excludeSemantics: true,
      label: etiqueta,
      onTap: alTocar,
      child: InkWell(
        onTap: alTocar,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: PestanasPanelEmpresa.altoMinimo,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: AnimatedDefaultTextStyle(
                duration: MovimientoEmpresa.duracion(
                  context,
                  MovimientoEmpresa.presion,
                ),
                style: (estilo ?? const TextStyle()).copyWith(
                  color: activa ? colorActivo : colorInactivo,
                  fontWeight: activa ? FontWeight.w700 : FontWeight.w500,
                ),
                child: Text(
                  etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
