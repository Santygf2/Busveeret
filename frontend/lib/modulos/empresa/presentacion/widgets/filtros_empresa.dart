import 'package:material_ui/material_ui.dart';

/// Opción de [FiltrosEmpresa] con la cantidad de resultados que tiene.
typedef OpcionFiltro<T> = ({T valor, String nombre, int cantidad});

/// Fila de filtros que se desliza, con el conteo de cada opción.
///
/// Si el filtro se elige desde otra parte del panel, la fila se acomoda para
/// que la opción activa quede a la vista.
class FiltrosEmpresa<T> extends StatefulWidget {
  const FiltrosEmpresa({
    super.key,
    required this.opciones,
    required this.seleccionada,
    required this.alSeleccionar,
  });

  final List<OpcionFiltro<T>> opciones;
  final T seleccionada;
  final ValueChanged<T> alSeleccionar;

  @override
  State<FiltrosEmpresa<T>> createState() => _FiltrosEmpresaState<T>();
}

class _FiltrosEmpresaState<T> extends State<FiltrosEmpresa<T>> {
  final _desplazamiento = ScrollController();
  final _llaveActiva = GlobalKey();

  @override
  void initState() {
    super.initState();
    _mostrarActiva();
  }

  @override
  void didUpdateWidget(FiltrosEmpresa<T> anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.seleccionada != widget.seleccionada) _mostrarActiva();
  }

  void _mostrarActiva() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final objetivo = _llaveActiva.currentContext?.findRenderObject();
      if (!mounted || objetivo == null || !_desplazamiento.hasClients) return;
      // Solo mueve esta fila: la página se queda donde está.
      _desplazamiento.position.ensureVisible(objetivo, alignment: 0.5);
    });
  }

  @override
  void dispose() {
    _desplazamiento.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SingleChildScrollView(
      controller: _desplazamiento,
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final opcion in widget.opciones)
            Padding(
              key: opcion.valor == widget.seleccionada ? _llaveActiva : null,
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                  '${opcion.nombre} ${opcion.cantidad}',
                  style: opcion.valor == widget.seleccionada
                      ? TextStyle(
                          color: tema.colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        )
                      : null,
                ),
                side: opcion.valor == widget.seleccionada
                    ? BorderSide(color: tema.colorScheme.primary)
                    : null,
                selected: opcion.valor == widget.seleccionada,
                showCheckmark: false,
                onSelected: (_) => widget.alSeleccionar(opcion.valor),
              ),
            ),
        ],
      ),
    );
  }
}

/// Campo de búsqueda con botón para borrar lo escrito.
class BuscadorEmpresa extends StatelessWidget {
  const BuscadorEmpresa({
    super.key,
    required this.controlador,
    required this.ayuda,
    required this.alCambiar,
  });

  final TextEditingController controlador;
  final String ayuda;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controlador,
      onChanged: (_) => alCambiar(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: ayuda,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: controlador.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Borrar búsqueda',
                onPressed: () {
                  controlador.clear();
                  alCambiar();
                },
                icon: const Icon(Icons.close_rounded),
              ),
      ),
    );
  }
}

/// Mensaje cuando la búsqueda o el filtro no deja resultados.
class SinResultadosEmpresa extends StatelessWidget {
  const SinResultadosEmpresa({
    super.key,
    required this.icono,
    required this.texto,
    this.etiquetaLimpiar,
    this.alLimpiar,
  });

  final IconData icono;
  final String texto;
  final String? etiquetaLimpiar;
  final VoidCallback? alLimpiar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Icon(icono, size: 34, color: tema.textTheme.bodyMedium?.color),
          const SizedBox(height: 10),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyMedium,
          ),
          if (alLimpiar != null)
            TextButton(
              onPressed: alLimpiar,
              child: Text(etiquetaLimpiar ?? 'Quitar filtros'),
            ),
        ],
      ),
    );
  }
}
