import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../../flota_bus/presentacion/widgets/mapa_busveeret_osm.dart';
import '../../../particulares/datos/repositorio_particulares.dart';
import '../../../particulares/modelos/modelos_particulares.dart';

/// Vista de Pasajero Particular (Tarea 4.3):
/// - Selector de destino, cantidad de personas y viaje con mascota (redirige a registro si no tiene).
/// - Mapa OSM + listado de vehículos en curso y programados compatibles.
/// - Ficha con placa, nombre del conductor, precio COP, cupos, ETA y seguimiento de solicitud.
class PantallaPasajeroParticular extends ConsumerStatefulWidget {
  const PantallaPasajeroParticular({
    super.key,
    this.mostrarAppBar = true,
  });

  final bool mostrarAppBar;

  @override
  ConsumerState<PantallaPasajeroParticular> createState() =>
      _PantallaPasajeroParticularState();
}

class _PantallaPasajeroParticularState
    extends ConsumerState<PantallaPasajeroParticular> {
  final _destinoCtrl = TextEditingController();

  int _cantidadPersonas = 1;
  bool _llevaMascota = false;
  List<Mascota> _mascotas = const [];
  Mascota? _mascotaSeleccionada;

  List<FichaParticularCompatible> _resultados = const [];
  ReservaParticular? _reservaActiva;
  bool _cargando = true;
  bool _solicitando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _inicializar();
  }

  @override
  void dispose() {
    _destinoCtrl.dispose();
    super.dispose();
  }

  Future<void> _inicializar() async {
    final repo = ref.read(proveedorRepositorioParticulares);
    final mascotas = await repo.listarMisMascotas();
    if (!mounted) return;
    setState(() {
      _mascotas = mascotas;
      _mascotaSeleccionada = mascotas.isNotEmpty ? mascotas.first : null;
    });
    await _buscar();
  }

  Future<void> _buscar() async {
    if (_llevaMascota && _mascotaSeleccionada == null) {
      setState(() {
        _resultados = const [];
        _cargando = false;
      });
      return;
    }

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final encontrados =
          await ref.read(proveedorRepositorioParticulares).buscarParticulares(
                destinoTexto: _destinoCtrl.text,
                cantidadPersonas: _cantidadPersonas,
                llevaMascota: _llevaMascota,
                mascota: _mascotaSeleccionada,
              );
      if (!mounted) return;
      setState(() => _resultados = encontrados);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  Future<void> _irARegistrarMascota() async {
    final nuevaMascota = await context.push<Mascota>(RutasApp.registroMascota);
    if (nuevaMascota != null && mounted) {
      setState(() {
        _mascotas = [nuevaMascota, ..._mascotas];
        _mascotaSeleccionada = nuevaMascota;
      });
      await _buscar();
    }
  }

  Future<void> _solicitarCupo(FichaParticularCompatible ficha) async {
    setState(() {
      _solicitando = true;
      _error = null;
    });
    try {
      final reserva =
          await ref.read(proveedorRepositorioParticulares).solicitarReserva(
                rutaId: ficha.ruta.id,
                cantidadPersonas: _cantidadPersonas,
                llevaMascota: _llevaMascota,
                mascotaId: _llevaMascota ? _mascotaSeleccionada?.id : null,
              );
      if (!mounted) return;
      setState(() => _reservaActiva = reserva);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud enviada al conductor particular.'),
        ),
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _solicitando = false);
      }
    }
  }

  Future<void> _cancelarReserva() async {
    final reserva = _reservaActiva;
    if (reserva == null) return;
    setState(() => _solicitando = true);
    try {
      final cancelada = await ref
          .read(proveedorRepositorioParticulares)
          .cancelarReserva(reserva.id);
      if (!mounted) return;
      setState(() => _reservaActiva = cancelada);
    } finally {
      if (mounted) {
        setState(() => _solicitando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final faltaMascota = _llevaMascota && _mascotaSeleccionada == null;

    final marcadores = _resultados
        .where((f) => f.ruta.ubicacionActual != null)
        .map(
          (f) => MarcadorBusMapa(
            viajeId: f.ruta.id,
            etiqueta: f.ruta.placaVehiculo,
            coordenada: f.ruta.ubicacionActual!,
            etaMinutos: f.etaMinutos,
          ),
        )
        .toList();

    return Scaffold(
      appBar: widget.mostrarAppBar
          ? AppBar(
              leading: IconButton(
                tooltip: 'Volver',
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              title: const Text('Viajes particulares'),
            )
          : null,
      body: SafeArea(
        bottom: widget.mostrarAppBar,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: 'En curso y programados',
                      tono: TonoInsigniaEstado.informativo,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: CampoEntradaBusveeret(
                          etiqueta: 'Destino',
                          controlador: _destinoCtrl,
                          textoSugerencia: 'Universidades, Aeropuerto...',
                          alEnviar: (_) => _buscar(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 54,
                        child: FilledButton(
                          onPressed: _cargando ? null : _buscar,
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Buscar'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Cantidad de personas',
                          style: tema.textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        onPressed: _cantidadPersonas > 1
                            ? () {
                                setState(() => _cantidadPersonas -= 1);
                                _buscar();
                              }
                            : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      Text(
                        '$_cantidadPersonas',
                        style: TipografiaBusveeret.credencialTabular(
                          color: tema.colorScheme.onSurface,
                          tamano: 20,
                        ),
                      ),
                      IconButton(
                        onPressed: _cantidadPersonas < 6
                            ? () {
                                setState(() => _cantidadPersonas += 1);
                                _buscar();
                              }
                            : null,
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Viajo con mascota'),
                    value: _llevaMascota,
                    onChanged: (v) {
                      setState(() => _llevaMascota = v);
                      _buscar();
                    },
                  ),
                  if (faltaMascota) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: ColoresBusveeret.turnoAmbarFondo,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: ColoresBusveeret.turnoAmbar
                              .withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Registra tu mascota antes de buscar',
                            style: tema.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Necesitamos su especie, tamaño y foto del carnet de vacunas para filtrar vehículos pet-friendly.',
                            style: tema.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 12),
                          BotonAccionBusveeret(
                            etiqueta: 'Registrar mascota con carnet',
                            icono: Icons.pets_rounded,
                            alPresionar: _irARegistrarMascota,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else if (_llevaMascota && _mascotas.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      children: _mascotas.map((m) {
                        return ChoiceChip(
                          label: Text(
                            '${m.nombre} (${m.especie.etiqueta}, ${m.tamano.etiqueta})',
                          ),
                          selected: _mascotaSeleccionada?.id == m.id,
                          onSelected: (_) {
                            setState(() => _mascotaSeleccionada = m);
                            _buscar();
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_reservaActiva != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: ColoresBusveeret.rutaCianFondo,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: ColoresBusveeret.rutaCian
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              Text(
                                'Seguimiento de solicitud',
                                style: tema.textTheme.titleMedium,
                              ),
                              InsigniaEstado(
                                texto: _reservaActiva!.estado.etiqueta,
                                tono: _reservaActiva!.estado ==
                                        EstadoReservaParticular.aceptada
                                    ? TonoInsigniaEstado.activo
                                    : TonoInsigniaEstado.pendiente,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Reserva ${_reservaActiva!.id} · ${_reservaActiva!.cantidadPersonas} cupo(s)',
                            style: tema.textTheme.bodyMedium,
                          ),
                          if (_reservaActiva!.estado ==
                                  EstadoReservaParticular.pendiente ||
                              _reservaActiva!.estado ==
                                  EstadoReservaParticular.aceptada) ...[
                            const SizedBox(height: 10),
                            BotonAccionBusveeret(
                              etiqueta: 'Cancelar solicitud',
                              variante: VarianteBotonBusveeret.secundario,
                              cargando: _solicitando,
                              alPresionar: _cancelarReserva,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  MapaBusveeretOsm(
                    centro: const CoordenadaGeo(
                      latitud: 3.4320,
                      longitud: -76.5340,
                    ),
                    ubicacionPasajero: const CoordenadaGeo(
                      latitud: 3.4320,
                      longitud: -76.5340,
                    ),
                    buses: marcadores,
                    altura: 200,
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: ColoresBusveeret.alertaRoja,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_cargando)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_resultados.isEmpty && !faltaMascota)
                    Text(
                      'No encontramos vehículos particulares compatibles con tu búsqueda.',
                      style: tema.textTheme.bodyMedium,
                    )
                  else
                    for (var i = 0; i < _resultados.length; i++) ...[
                      _TarjetaParticularCompatible(
                        ficha: _resultados[i],
                        solicitando: _solicitando,
                        alSolicitar: () => _solicitarCupo(_resultados[i]),
                      ),
                      if (i < _resultados.length - 1) const Divider(),
                    ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TarjetaParticularCompatible extends StatelessWidget {
  const _TarjetaParticularCompatible({
    required this.ficha,
    required this.solicitando,
    required this.alSolicitar,
  });

  final FichaParticularCompatible ficha;
  final bool solicitando;
  final VoidCallback alSolicitar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ruta = ficha.ruta;
    final textoTiempo = ficha.etaMinutos != null
        ? 'ETA ${ficha.etaMinutos!.ceil()} min'
        : 'Salida ${ruta.horaSalida.hour.toString().padLeft(2, '0')}:${ruta.horaSalida.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${ruta.origenNombre} a ${ruta.destinoNombre}',
                style: tema.textTheme.titleMedium,
              ),
              InsigniaEstado(
                texto: textoTiempo,
                tono: ruta.tipo == TipoRutaParticular.enCurso
                    ? TonoInsigniaEstado.activo
                    : TonoInsigniaEstado.informativo,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${ruta.nombreConductor} · Placa ${ruta.placaVehiculo} · ${ruta.cuposDisponibles} cupos libres',
            style: tema.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            '${ValidadoresFormulario.formatearCop(ruta.precioIndividualCop)} por persona · ${ruta.politicaMascotas.resumenVisible}',
            style: tema.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          BotonAccionBusveeret(
            etiqueta: 'Solicitar cupo',
            cargando: solicitando,
            alPresionar: alSolicitar,
          ),
        ],
      ),
    );
  }
}
