import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../dominio/alertas_flota.dart';
import '../../dominio/geometria_ruta.dart';
import '../widgets/ficha_bus_empresa.dart';
import '../widgets/filtros_empresa.dart';
import '../widgets/mapa_flota_empresa.dart';
import '../widgets/movimiento_empresa.dart';
import '../widgets/pulso_rutas.dart';

/// Qué buses se ven en el mapa: todos, los que requieren atención o los de
/// una sola ruta.
typedef FiltroMapa = ({bool porAtender, String? rutaId});

const FiltroMapa filtroMapaTodos = (porAtender: false, rutaId: null);
const FiltroMapa filtroMapaPorAtender = (porAtender: true, rutaId: null);

/// Pestaña "Mapa vivo": mapa de la flota, ficha del bus y lista de viajes.
class SeccionMapaVivo extends StatelessWidget {
  const SeccionMapaVivo({
    super.key,
    required this.viajes,
    required this.rutas,
    required this.conductores,
    required this.ahora,
    required this.alertas,
    required this.filtro,
    required this.alFiltrar,
    required this.seleccionadoId,
    required this.alSeleccionar,
    this.actualizadoEn,
    this.errorEnVivo,
  });

  final List<ViajeBusActivo> viajes;
  final List<RutaBus> rutas;
  final List<ConductorBus> conductores;
  final DateTime ahora;

  /// Alertas por id de viaje.
  final Map<String, Set<AlertaBus>> alertas;
  final FiltroMapa filtro;
  final ValueChanged<FiltroMapa> alFiltrar;
  final String? seleccionadoId;
  final ValueChanged<String?> alSeleccionar;
  final DateTime? actualizadoEn;
  final String? errorEnVivo;

  void _seleccionar(String? id) =>
      alSeleccionar(id == seleccionadoId ? null : id);

  bool _cumple(ViajeBusActivo v) =>
      (!filtro.porAtender || alertas.containsKey(v.id)) &&
      (filtro.rutaId == null || v.rutaId == filtro.rutaId);

  List<OpcionFiltro<FiltroMapa>> _opciones() {
    final porRuta = <String, int>{};
    for (final v in viajes) {
      porRuta[v.rutaId] = (porRuta[v.rutaId] ?? 0) + 1;
    }
    return [
      (valor: filtroMapaTodos, nombre: 'Todos', cantidad: viajes.length),
      if (alertas.isNotEmpty || filtro.porAtender)
        (
          valor: filtroMapaPorAtender,
          nombre: 'Por atender',
          cantidad: alertas.length,
        ),
      for (final r in rutas)
        if (porRuta.containsKey(r.id) || r.id == filtro.rutaId)
          (
            valor: (porAtender: false, rutaId: r.id),
            nombre: EtiquetasFlota.codigoRuta(r.nombre),
            cantidad: porRuta[r.id] ?? 0,
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final rutasPorId = {for (final r in rutas) r.id: r};
    final conductoresPorId = {for (final c in conductores) c.id: c};
    final sinFiltro = filtro == filtroMapaTodos;
    final visibles = sinFiltro ? viajes : viajes.where(_cumple).toList();
    // Con una ruta elegida, el mapa se acerca a su recorrido.
    final rutasDelMapa = filtro.rutaId == null
        ? rutas
        : [?rutasPorId[filtro.rutaId]];
    final idsVisibles = {for (final v in visibles) v.rutaId};
    final seleccionado = visibles
        .where((v) => v.id == seleccionadoId)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (viajes.isNotEmpty || !sinFiltro) ...[
          FiltrosEmpresa<FiltroMapa>(
            opciones: _opciones(),
            seleccionada: filtro,
            alSeleccionar: alFiltrar,
          ),
          const SizedBox(height: 10),
        ],
        MapaFlotaEmpresa(
          viajes: visibles,
          rutas: rutasDelMapa,
          ahora: ahora,
          seleccionadoId: seleccionado?.id,
          alSeleccionar: alSeleccionar,
        ),
        const SizedBox(height: 10),
        _EstadoEnVivo(
          actualizadoEn: actualizadoEn,
          ahora: ahora,
          error: errorEnVivo,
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
                    ahora: ahora,
                    alCerrar: () => alSeleccionar(null),
                  ),
                ),
        ),
        PulsoRutas(
          // Con todos los buses: el Pulso compara cada uno con sus vecinos.
          viajes: viajes,
          rutas: sinFiltro
              ? rutas
              : [
                  for (final r in rutas)
                    if (idsVisibles.contains(r.id)) r,
                ],
          conductores: conductores,
          ahora: ahora,
          seleccionadoId: seleccionado?.id,
          alSeleccionar: _seleccionar,
        ),
        const SizedBox(height: 18),
        Text(
          'Buses en ruta (${visibles.length})',
          style: tema.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        if (visibles.isEmpty && !sinFiltro)
          SinResultadosEmpresa(
            icono: Icons.directions_bus_outlined,
            texto: filtro.porAtender
                ? 'Ningún bus requiere atención ahora.'
                : 'Esta ruta no tiene buses en este momento.',
            etiquetaLimpiar: 'Ver todos los buses',
            alLimpiar: () => alFiltrar(filtroMapaTodos),
          )
        else if (visibles.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No hay buses en ruta ahora. Cuando un conductor inicie su '
              'recorrido, aparece aquí y en el mapa.',
              style: tema.textTheme.bodyMedium,
            ),
          )
        else
          for (final viaje in visibles)
            _FilaBus(
              key: ValueKey(viaje.id),
              viaje: viaje,
              ruta: rutasPorId[viaje.rutaId],
              conductor: conductoresPorId[viaje.conductorId],
              ahora: ahora,
              alertas: alertas[viaje.id] ?? const {},
              seleccionado: viaje.id == seleccionadoId,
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
    required this.alertas,
    this.ruta,
    this.conductor,
  });

  final Set<AlertaBus> alertas;

  final ViajeBusActivo viaje;
  final RutaBus? ruta;
  final ConductorBus? conductor;
  final DateTime ahora;
  final bool seleccionado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (estado, tono) = switch (alertas) {
      _ when alertas.contains(AlertaBus.sinSenal) => (
        'Sin señal',
        TonoInsigniaEstado.pendiente,
      ),
      _ when alertas.contains(AlertaBus.fueraDeRuta) => (
        'Fuera de ruta',
        TonoInsigniaEstado.pendiente,
      ),
      _ when alertas.contains(AlertaBus.turnoVencido) => (
        'Turno vencido',
        TonoInsigniaEstado.pendiente,
      ),
      _ when alertas.contains(AlertaBus.pegado) => (
        'Va pegado',
        TonoInsigniaEstado.pendiente,
      ),
      _ => ('En ruta', TonoInsigniaEstado.activo),
    };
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
                  // Con letra grande el estado no le quita todo al nombre.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.4,
                    ),
                    child: InsigniaEstado(texto: estado, tono: tono),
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
