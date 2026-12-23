import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../dominio/geometria_ruta.dart';
import '../widgets/ficha_bus_empresa.dart';
import '../widgets/mapa_flota_empresa.dart';
import '../widgets/movimiento_empresa.dart';
import '../widgets/pulso_rutas.dart';

/// Pestaña "Mapa vivo": mapa de la flota, ficha del bus y lista de viajes.
class SeccionMapaVivo extends StatefulWidget {
  const SeccionMapaVivo({
    super.key,
    required this.viajes,
    required this.rutas,
    required this.conductores,
    required this.ahora,
    this.actualizadoEn,
    this.errorEnVivo,
  });

  final List<ViajeBusActivo> viajes;
  final List<RutaBus> rutas;
  final List<ConductorBus> conductores;
  final DateTime ahora;
  final DateTime? actualizadoEn;
  final String? errorEnVivo;

  @override
  State<SeccionMapaVivo> createState() => _SeccionMapaVivoState();
}

class _SeccionMapaVivoState extends State<SeccionMapaVivo> {
  String? _seleccionadoId;

  void _seleccionar(String? id) {
    setState(() => _seleccionadoId = id == _seleccionadoId ? null : id);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final rutasPorId = {for (final r in widget.rutas) r.id: r};
    final conductoresPorId = {for (final c in widget.conductores) c.id: c};
    final seleccionado = widget.viajes
        .where((v) => v.id == _seleccionadoId)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MapaFlotaEmpresa(
          viajes: widget.viajes,
          rutas: widget.rutas,
          ahora: widget.ahora,
          seleccionadoId: seleccionado?.id,
          alSeleccionar: (id) => setState(() => _seleccionadoId = id),
        ),
        const SizedBox(height: 10),
        _EstadoEnVivo(
          actualizadoEn: widget.actualizadoEn,
          ahora: widget.ahora,
          error: widget.errorEnVivo,
        ),
        AnimatedSize(
          duration: MovimientoEmpresa.duracion(context, MovimientoEmpresa.paso),
          curve: MovimientoEmpresa.salida,
          alignment: Alignment.topCenter,
          child: seleccionado == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: FichaBusEmpresa(
                    key: ValueKey(seleccionado.id),
                    viaje: seleccionado,
                    ruta: rutasPorId[seleccionado.rutaId],
                    conductor: conductoresPorId[seleccionado.conductorId],
                    ahora: widget.ahora,
                    alCerrar: () => setState(() => _seleccionadoId = null),
                  ),
                ),
        ),
        PulsoRutas(
          viajes: widget.viajes,
          rutas: widget.rutas,
          conductores: widget.conductores,
          ahora: widget.ahora,
          seleccionadoId: seleccionado?.id,
          alSeleccionar: _seleccionar,
        ),
        const SizedBox(height: 18),
        Text(
          'Buses en ruta (${widget.viajes.length})',
          style: tema.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        if (widget.viajes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No hay buses en ruta ahora. Cuando un conductor inicie su '
              'recorrido, aparece aquí y en el mapa.',
              style: tema.textTheme.bodyMedium,
            ),
          )
        else
          for (final viaje in widget.viajes)
            _FilaBus(
              key: ValueKey(viaje.id),
              viaje: viaje,
              ruta: rutasPorId[viaje.rutaId],
              conductor: conductoresPorId[viaje.conductorId],
              ahora: widget.ahora,
              seleccionado: viaje.id == _seleccionadoId,
              alTocar: () => _seleccionar(viaje.id),
            ),
      ],
    );
  }
}

class _EstadoEnVivo extends StatelessWidget {
  const _EstadoEnVivo({
    required this.actualizadoEn,
    required this.ahora,
    this.error,
  });

  final DateTime? actualizadoEn;
  final DateTime ahora;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final conError = error != null;
    final color = conError
        ? ColoresBusveeret.alertaRoja
        : ColoresBusveeret.operacionVerde;
    final texto = conError
        ? 'Sin conexión con el tablero. Reintentando…'
        : actualizadoEn == null
        ? 'Conectando con la flota…'
        : 'En vivo · actualizado ${EtiquetasFlota.haceCuanto(actualizadoEn!, ahora)}';
    return Semantics(
      liveRegion: true,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  texto,
                  style: tema.textTheme.labelMedium?.copyWith(
                    color: conError ? color : tema.textTheme.bodyMedium?.color,
                  ),
                ),
              ),
            ],
          ),
          Text(
            'Toca un bus para ver su ficha',
            style: tema.textTheme.labelSmall?.copyWith(
              color: tema.textTheme.bodyMedium?.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaBus extends StatelessWidget {
  const _FilaBus({
    super.key,
    required this.viaje,
    required this.ahora,
    required this.seleccionado,
    required this.alTocar,
    this.ruta,
    this.conductor,
  });

  final ViajeBusActivo viaje;
  final RutaBus? ruta;
  final ConductorBus? conductor;
  final DateTime ahora;
  final bool seleccionado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final sinSenal = EtiquetasFlota.sinSenal(viaje, ahora);
    final codigo = ruta == null
        ? 'Ruta no encontrada'
        : EtiquetasFlota.codigoRuta(ruta!.nombre);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: PresionableEmpresa(
        child: Material(
          color: seleccionado
              ? ColoresBusveeret.operacionVerde.withValues(alpha: 0.08)
              : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: seleccionado
                  ? ColoresBusveeret.operacionVerde.withValues(alpha: 0.6)
                  : tema.colorScheme.outline,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: alTocar,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          conductor?.nombre ?? 'Conductor ${viaje.conductorId}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$codigo · ${viaje.velocidadKmh.toStringAsFixed(0)} km/h · '
                          '${GeometriaRuta.puntoCardinal(viaje.rumboGrados)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InsigniaEstado(
                    texto: sinSenal ? 'Sin señal' : 'En ruta',
                    tono: sinSenal
                        ? TonoInsigniaEstado.pendiente
                        : TonoInsigniaEstado.activo,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
