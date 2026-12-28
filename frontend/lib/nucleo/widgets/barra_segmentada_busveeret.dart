import 'package:material_ui/material_ui.dart';

import '../../app/tema/colores_busveeret.dart';

/// Opción individual para [BarraSegmentadaBusveeret].
class OpcionSegmentada<T> {
  const OpcionSegmentada({required this.valor, required this.etiqueta});

  final T valor;
  final String etiqueta;
}

/// Selector segmentado de un toque con indicador claro de opción activa.
///
/// Cada opción mide al menos 48 px de alto y anuncia si está seleccionada.
class BarraSegmentadaBusveeret<T> extends StatelessWidget {
  const BarraSegmentadaBusveeret({
    super.key,
    required this.opciones,
    required this.valorSeleccionado,
    required this.alSeleccionar,
  });

  final List<OpcionSegmentada<T>> opciones;
  final T valorSeleccionado;
  final ValueChanged<T> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esOscuro = tema.brightness == Brightness.dark;

    final fondoContenedor = esOscuro
        ? const Color(0xFF10161D)
        : const Color(0xFFE9EEF3);
    final fondoActivo = esOscuro
        ? ColoresBusveeret.superficieVariante
        : ColoresBusveeret.superficieClara;
    final textoActivo = esOscuro
        ? ColoresBusveeret.tintaClara
        : ColoresBusveeret.tinta;
    final textoInactivo = esOscuro
        ? ColoresBusveeret.tintaClaraSecundaria
        : ColoresBusveeret.tintaSecundaria;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: fondoContenedor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: tema.colorScheme.outline.withValues(alpha: 0.65),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: opciones.map((opcion) {
            final seleccionada = opcion.valor == valorSeleccionado;
            return Expanded(
              child: Semantics(
                button: true,
                selected: seleccionada,
                inMutuallyExclusiveGroup: true,
                child: GestureDetector(
                  onTap: () => alSeleccionar(opcion.valor),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: seleccionada ? fondoActivo : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: seleccionada && esOscuro
                          ? Border.all(
                              color: ColoresBusveeret.rutaCianCabina.withValues(
                                alpha: 0.35,
                              ),
                            )
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      opcion.etiqueta,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.labelMedium?.copyWith(
                        color: seleccionada ? textoActivo : textoInactivo,
                        fontWeight: seleccionada
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
