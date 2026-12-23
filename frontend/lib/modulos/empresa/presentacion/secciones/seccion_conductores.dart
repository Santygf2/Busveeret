import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../dominio/texto_busqueda.dart';
import '../widgets/filtros_empresa.dart';
import '../widgets/movimiento_empresa.dart';
import '../widgets/turnos_conductor.dart';

enum FiltroConductores { todos, enRuta, activos, inactivos, sinRuta, sinTurnos }

/// Pestaña "Conductores" del panel de flota: búsqueda, filtros y fichas.
class SeccionConductores extends StatefulWidget {
  const SeccionConductores({
    super.key,
    required this.conductores,
    required this.rutas,
    required this.procesando,
    required this.alRegistrar,
    required this.alEditar,
    required this.alDesactivar,
    required this.alReactivar,
    required this.viajes,
    required this.filtro,
    required this.alFiltrar,
    required this.alVerEnMapa,
  });

  /// Buses en la calle ahora: dicen quién está manejando.
  final List<ViajeBusActivo> viajes;
  final FiltroConductores filtro;
  final ValueChanged<FiltroConductores> alFiltrar;
  final ValueChanged<ViajeBusActivo> alVerEnMapa;
  final List<ConductorBus> conductores;
  final List<RutaBus> rutas;
  final bool procesando;
  final VoidCallback alRegistrar;
  final ValueChanged<ConductorBus> alEditar;
  final ValueChanged<ConductorBus> alDesactivar;
  final ValueChanged<ConductorBus> alReactivar;

  @override
  State<SeccionConductores> createState() => _SeccionConductoresState();
}

class _SeccionConductoresState extends State<SeccionConductores> {
  final _busquedaCtrl = TextEditingController();

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  bool _sinRuta(ConductorBus c) =>
      c.rutaHabitualId == null ||
      !widget.rutas.any((r) => r.id == c.rutaHabitualId);

  ViajeBusActivo? _viajeDe(ConductorBus c) {
    for (final v in widget.viajes) {
      if (v.conductorId == c.id) return v;
    }
    return null;
  }

  bool _cumpleFiltro(ConductorBus c, FiltroConductores filtro) =>
      switch (filtro) {
        FiltroConductores.todos => true,
        FiltroConductores.activos => c.activo,
        FiltroConductores.inactivos => !c.activo,
        FiltroConductores.sinRuta => c.activo && _sinRuta(c),
        FiltroConductores.sinTurnos => c.activo && c.horariosTurno.isEmpty,
        FiltroConductores.enRuta => _viajeDe(c) != null,
      };

  List<ConductorBus> get _visibles {
    return [
      for (final c in widget.conductores)
        if (_cumpleFiltro(c, widget.filtro) &&
            TextoBusqueda.coincide(_busquedaCtrl.text, [
              c.nombre,
              c.cedula,
              ?_nombreRuta(c),
            ]))
          c,
    ];
  }

  void _limpiar() {
    _busquedaCtrl.clear();
    setState(() {});
    widget.alFiltrar(FiltroConductores.todos);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final visibles = _visibles;
    int contar(FiltroConductores f) =>
        widget.conductores.where((c) => _cumpleFiltro(c, f)).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PresionableEmpresa(
          child: BotonAccionBusveeret(
            etiqueta: 'Registrar conductor',
            icono: Icons.person_add_alt_1_rounded,
            cargando: widget.procesando,
            alPresionar: widget.alRegistrar,
          ),
        ),
        const SizedBox(height: 16),
        BuscadorEmpresa(
          controlador: _busquedaCtrl,
          ayuda: 'Nombre, cédula o ruta',
          alCambiar: () => setState(() {}),
        ),
        const SizedBox(height: 12),
        FiltrosEmpresa<FiltroConductores>(
          opciones: [
            for (final (filtro, nombre, siempre) in const [
              (FiltroConductores.todos, 'Todos', true),
              (FiltroConductores.enRuta, 'En ruta', false),
              (FiltroConductores.activos, 'Activos', true),
              (FiltroConductores.inactivos, 'Inactivos', true),
              (FiltroConductores.sinRuta, 'Sin ruta', true),
              (FiltroConductores.sinTurnos, 'Sin turnos', false),
            ])
              if (siempre || filtro == widget.filtro || contar(filtro) > 0)
                (valor: filtro, nombre: nombre, cantidad: contar(filtro)),
          ],
          seleccionada: widget.filtro,
          alSeleccionar: widget.alFiltrar,
        ),
        const SizedBox(height: 14),
        if (visibles.isEmpty)
          widget.conductores.isEmpty
              ? const SinResultadosEmpresa(
                  icono: Icons.badge_outlined,
                  texto:
                      'Aún no tienes conductores. Registra el primero con su '
                      'cédula.',
                )
              : SinResultadosEmpresa(
                  icono: Icons.person_search_rounded,
                  texto: 'Ningún conductor coincide con la búsqueda.',
                  etiquetaLimpiar: 'Ver todos los conductores',
                  alLimpiar: _limpiar,
                )
        else
          for (final conductor in visibles) ...[
            _FichaConductor(
              key: ValueKey(conductor.id),
              conductor: conductor,
              nombreRuta: _nombreRuta(conductor),
              alVerEnMapa: switch (_viajeDe(conductor)) {
                final viaje? => () => widget.alVerEnMapa(viaje),
                null => null,
              },
              procesando: widget.procesando,
              alEditar: () => widget.alEditar(conductor),
              alDesactivar: () => widget.alDesactivar(conductor),
              alReactivar: () => widget.alReactivar(conductor),
            ),
            const SizedBox(height: 10),
          ],
        if (visibles.isNotEmpty && visibles.length < widget.conductores.length)
          Text(
            'Mostrando ${visibles.length} de ${widget.conductores.length}',
            textAlign: TextAlign.center,
            style: tema.textTheme.labelMedium,
          ),
      ],
    );
  }

  String? _nombreRuta(ConductorBus c) {
    for (final ruta in widget.rutas) {
      if (ruta.id == c.rutaHabitualId) return ruta.nombre;
    }
    return null;
  }
}

class _FichaConductor extends StatelessWidget {
  const _FichaConductor({
    super.key,
    required this.conductor,
    required this.nombreRuta,
    required this.procesando,
    required this.alEditar,
    required this.alDesactivar,
    required this.alReactivar,
    this.alVerEnMapa,
  });

  /// `null` si el conductor no está manejando ahora.
  final VoidCallback? alVerEnMapa;
  final ConductorBus conductor;
  final String? nombreRuta;
  final bool procesando;
  final VoidCallback alEditar;
  final VoidCallback alDesactivar;
  final VoidCallback alReactivar;

  static String _iniciales(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    final primera = partes.first.characters.first;
    final segunda = partes.length > 1 ? partes[1].characters.first : '';
    return (primera + segunda).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final activo = conductor.activo;
    final colorSecundario =
        tema.textTheme.bodyMedium?.color ?? tema.colorScheme.onSurface;

    return Material(
      color: tema.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: tema.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: procesando ? null : alEditar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Opacity(
                opacity: activo ? 1 : 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: activo
                              ? tema.colorScheme.primaryContainer
                              : tema.colorScheme.outline,
                          child: Text(
                            _iniciales(conductor.nombre),
                            style: tema.textTheme.labelLarge?.copyWith(
                              color: activo
                                  ? tema.colorScheme.primary
                                  : tema.colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                conductor.nombre,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: tema.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'C.C. ${conductor.cedula}',
                                style: TipografiaBusveeret.credencialTabular(
                                  color: colorSecundario,
                                  tamano: 14,
                                ),
                              ),
                              const SizedBox(height: 6),
                              InsigniaEstado(
                                texto: activo ? 'Activo' : 'Inactivo',
                                tono: activo
                                    ? TonoInsigniaEstado.activo
                                    : TonoInsigniaEstado.alerta,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (alVerEnMapa != null) ...[
                      const _LineaDato(
                        icono: Icons.directions_bus_rounded,
                        texto: 'Manejando ahora',
                        color: Color(0xFF4ADE80),
                      ),
                      const SizedBox(height: 8),
                    ],
                    _LineaDato(
                      icono: Icons.alt_route_rounded,
                      texto: nombreRuta ?? 'Sin ruta asignada',
                      color: nombreRuta == null
                          ? ColoresBusveeret.turnoAmbar
                          : colorSecundario,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Icon(
                            Icons.schedule_rounded,
                            size: 17,
                            color: colorSecundario,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: conductor.horariosTurno.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    'Sin turnos definidos',
                                    style: tema.textTheme.bodyMedium?.copyWith(
                                      color: ColoresBusveeret.turnoAmbar,
                                    ),
                                  ),
                                )
                              : Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final turno in conductor.horariosTurno)
                                      _PastillaTurno(
                                        texto: TurnosConductor.etiqueta(turno),
                                      ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.end,
                children: [
                  if (alVerEnMapa != null)
                    TextButton.icon(
                      onPressed: alVerEnMapa,
                      icon: const Icon(Icons.my_location_rounded, size: 18),
                      label: const Text('Ver en el mapa'),
                    ),
                  if (activo)
                    TextButton(
                      onPressed: procesando ? null : alDesactivar,
                      style: TextButton.styleFrom(
                        foregroundColor: tema.textTheme.bodyMedium?.color,
                      ),
                      child: const Text('Desactivar'),
                    )
                  else
                    TextButton(
                      onPressed: procesando ? null : alReactivar,
                      child: const Text('Reactivar'),
                    ),
                  TextButton.icon(
                    onPressed: procesando ? null : alEditar,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LineaDato extends StatelessWidget {
  const _LineaDato({
    required this.icono,
    required this.texto,
    required this.color,
  });

  final IconData icono;
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icono, size: 17, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class _PastillaTurno extends StatelessWidget {
  const _PastillaTurno({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Text(
        texto,
        style: TipografiaBusveeret.credencialTabular(
          color: tema.colorScheme.onSurface,
          tamano: 13,
        ),
      ),
    );
  }
}
