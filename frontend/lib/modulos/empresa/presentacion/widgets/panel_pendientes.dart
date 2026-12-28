import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../dominio/pendientes_empresa.dart';
import 'movimiento_empresa.dart';

/// Lo que el administrador debería revisar hoy, plegado en una sola línea.
///
/// Al tocar un pendiente el panel abre la pestaña con el filtro ya puesto.
class PanelPendientes extends StatefulWidget {
  const PanelPendientes({
    super.key,
    required this.pendientes,
    required this.alAbrir,
  });

  final List<PendienteEmpresa> pendientes;
  final ValueChanged<PendienteEmpresa> alAbrir;

  @override
  State<PanelPendientes> createState() => _PanelPendientesState();
}

class _PanelPendientesState extends State<PanelPendientes> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final pendientes = widget.pendientes;
    if (pendientes.isEmpty) {
      return Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 18,
            color: ColoresBusveeret.operacionVerde,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Todo al día: nada por revisar.',
              style: tema.textTheme.bodyMedium,
            ),
          ),
        ],
      );
    }

    return Material(
      color: tema.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: ColoresBusveeret.turnoAmbar.withValues(alpha: 0.55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: MovimientoEmpresa.duracion(context, MovimientoEmpresa.paso),
        curve: MovimientoEmpresa.salida,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _abierto,
              child: InkWell(
                onTap: () => setState(() => _abierto = !_abierto),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.notifications_active_outlined,
                        size: 20,
                        color: ColoresBusveeret.turnoAmbar,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pendientes.length == 1
                                  ? '1 pendiente por revisar'
                                  : '${pendientes.length} pendientes por revisar',
                              style: tema.textTheme.titleMedium,
                            ),
                            if (!_abierto)
                              Text(
                                pendientes.first.texto,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tema.textTheme.bodyMedium,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: _abierto ? 0.5 : 0,
                        duration: MovimientoEmpresa.duracion(
                          context,
                          MovimientoEmpresa.paso,
                        ),
                        curve: MovimientoEmpresa.salida,
                        child: const Icon(Icons.expand_more_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_abierto)
              for (final pendiente in pendientes)
                _Fila(
                  titulo: pendiente.texto,
                  detalle: pendiente.motivo,
                  alTocar: () {
                    setState(() => _abierto = false);
                    widget.alAbrir(pendiente);
                  },
                ),
          ],
        ),
      ),
    );
  }
}

/// Guía para una empresa recién creada: qué hacer para tener buses en el mapa.
class PrimerosPasosEmpresa extends StatelessWidget {
  const PrimerosPasosEmpresa({
    super.key,
    required this.tieneRutas,
    required this.tieneConductores,
    required this.alCrearRuta,
    required this.alRegistrarConductor,
    this.alCompartirCodigo,
  });

  final bool tieneRutas;
  final bool tieneConductores;
  final VoidCallback alCrearRuta;
  final VoidCallback alRegistrarConductor;
  final VoidCallback? alCompartirCodigo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: tema.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: tema.colorScheme.primary.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
            child: Text(
              'Pon tu flota en marcha',
              style: tema.textTheme.titleMedium,
            ),
          ),
          _Fila(
            titulo: 'Crea tu primera ruta',
            detalle: 'Dibuja el recorrido y marca las paradas.',
            hecho: tieneRutas,
            alTocar: alCrearRuta,
          ),
          _Fila(
            titulo: 'Registra un conductor',
            detalle: 'Con su cédula, su ruta y sus turnos.',
            hecho: tieneConductores,
            alTocar: alRegistrarConductor,
          ),
          if (alCompartirCodigo != null)
            _Fila(
              titulo: 'Comparte el código de tu empresa',
              detalle: 'Con él y su cédula entran a la app.',
              hecho: false,
              alTocar: alCompartirCodigo!,
            ),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({
    required this.titulo,
    required this.detalle,
    required this.alTocar,
    this.hecho,
  });

  final String titulo;
  final String detalle;
  final VoidCallback alTocar;

  /// `null` si no es un paso de una guía.
  final bool? hecho;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final listo = hecho ?? false;
    return Semantics(
      button: !listo,
      child: InkWell(
        onTap: listo ? null : alTocar,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
          child: Row(
            children: [
              if (hecho != null) ...[
                Icon(
                  listo
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: listo
                      ? ColoresBusveeret.operacionVerde
                      : tema.textTheme.bodyMedium?.color,
                  semanticLabel: listo ? 'Hecho' : 'Pendiente',
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(detalle, style: tema.textTheme.bodyMedium),
                  ],
                ),
              ),
              if (!listo) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: tema.textTheme.bodyMedium?.color,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
