import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tema_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../../../reportes_ia/datos/repositorio_reportes_ia.dart';
import '../../../reportes_ia/modelos/modelos_reportes_ia.dart';
import '../../../flota_bus/datos/repositorio_flota_bus.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../../flota_bus/presentacion/widgets/mapa_busveeret_osm.dart';

/// Vista operativa de Cabina Oscura para Conductor de Bus (Tarea 4.4).
///
/// Incluye selección de ruta, validación visual estricta de turno (10 min antes
/// y verificación de finalización antes del fin de turno), transmisión GPS
/// continua (GTFS-RT) y cierre de recorrido.
class PantallaConductorBus extends ConsumerStatefulWidget {
  const PantallaConductorBus({
    super.key,
    this.relojActual,
  });

  /// Reloj inyectable para pruebas deterministas de la regla de turno.
  final DateTime Function()? relojActual;

  @override
  ConsumerState<PantallaConductorBus> createState() =>
      _PantallaConductorBusState();
}

class _PantallaConductorBusState extends ConsumerState<PantallaConductorBus> {
  List<RutaBus> _rutas = const [];
  List<TurnoHorario> _turnos = const [];
  String? _rutaSeleccionadaId;
  ViajeBusActivo? _viajeActivo;
  ReporteIncidente? _ultimaAnomaliaReportada;
  int _pulsosEnviados = 0;

  bool _cargando = true;
  bool _procesando = false;
  String? _error;

  DateTime get _ahora => widget.relojActual?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _cargarCabina();
  }

  Future<void> _cargarCabina() async {
    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final repo = ref.read(proveedorRepositorioFlotaBus);
      final cedula = ref.read(proveedorSesion)?.conductorBus?.cedula ?? '1020304050';
      final rutas = await repo.listarRutas();
      final turnos = await repo.obtenerTurnosConductorActual(cedula);
      final viaje = await repo.obtenerViajeActivoConductor();
      if (!mounted) return;
      setState(() {
        _rutas = rutas;
        _turnos = turnos;
        _viajeActivo = viaje;
        _rutaSeleccionadaId =
            viaje?.rutaId ?? (rutas.isNotEmpty ? rutas.first.id : null);
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  RutaBus? get _rutaSeleccionada {
    if (_rutaSeleccionadaId == null) return null;
    final coincidencia = _rutas.where((r) => r.id == _rutaSeleccionadaId);
    return coincidencia.isEmpty ? null : coincidencia.first;
  }

  Future<void> _iniciarRuta() async {
    final ruta = _rutaSeleccionada;
    if (ruta == null) return;

    final puntoInicio = ruta.geometriaVigente.isNotEmpty
        ? ruta.geometriaVigente.first
        : const CoordenadaGeo(latitud: 3.4516, longitud: -76.5320);

    setState(() {
      _procesando = true;
      _error = null;
    });

    try {
      final viaje = await ref
          .read(proveedorRepositorioFlotaBus)
          .iniciarViajeConductor(
            rutaId: ruta.id,
            latitudInicial: puntoInicio.latitud,
            longitudInicial: puntoInicio.longitud,
            turnosConductor: _turnos,
            ahora: _ahora,
          );
      if (!mounted) return;
      setState(() {
        _viajeActivo = viaje;
        _pulsosEnviados = 1;
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesando = false);
      }
    }
  }

  Future<void> _emitirPulsoGps() async {
    final actual = _viajeActivo;
    if (actual == null) return;

    setState(() {
      _procesando = true;
      _error = null;
    });

    try {
      final viaje = await ref
          .read(proveedorRepositorioFlotaBus)
          .enviarTelemetriaConductor(
            latitud: actual.latitud - 0.0022,
            longitud: actual.longitud - 0.0008,
            velocidadKmh: 31.5,
            rumboGrados: 185.0,
          );
      if (!mounted) return;
      setState(() {
        _viajeActivo = viaje;
        _pulsosEnviados += 1;
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesando = false);
      }
    }
  }

  Future<void> _reportarAnomalia(TipoIncidenteConductor tipo) async {
    final viaje = _viajeActivo;
    if (viaje == null) return;

    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      final reporte = await ref
          .read(proveedorRepositorioReportesIa)
          .reportarAnomaliaConductor(
            viajeBusId: viaje.id,
            rutaId: viaje.rutaId,
            tipo: tipo,
            latitud: viaje.latitud,
            longitud: viaje.longitud,
          );
      if (!mounted) return;
      setState(() => _ultimaAnomaliaReportada = reporte);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Anomalía publicada de inmediato: ${tipo.etiqueta}.'),
        ),
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesando = false);
      }
    }
  }

  Future<void> _abrirSelectorAnomalia() async {
    final seleccionada = await showModalBottomSheet<TipoIncidenteConductor>(
      context: context,
      backgroundColor: ColoresBusveeret.superficieCabina,
      builder: (contextSheet) {
        final tema = Theme.of(contextSheet);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Reportar anomalía en ruta',
                  style: tema.textTheme.titleLarge?.copyWith(
                    color: ColoresBusveeret.tintaClara,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Se publicará de inmediato para tu empresa y los pasajeros de esta ruta.',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: ColoresBusveeret.tintaClaraSecundaria,
                  ),
                ),
                const SizedBox(height: 14),
                for (final tipo in TipoIncidenteConductor.values) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: BotonAccionBusveeret(
                      etiqueta: tipo.etiqueta,
                      variante: VarianteBotonBusveeret.secundario,
                      alPresionar: () => Navigator.of(contextSheet).pop(tipo),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (seleccionada != null) {
      await _reportarAnomalia(seleccionada);
    }
  }

  Future<void> _finalizarRuta() async {
    setState(() {
      _procesando = true;
      _error = null;
    });

    try {
      await ref.read(proveedorRepositorioFlotaBus).finalizarViajeConductor();
      if (!mounted) return;
      setState(() {
        _viajeActivo = null;
        _pulsosEnviados = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ruta finalizada. Difusión GPS detenida.'),
        ),
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sesion = ref.watch(proveedorSesion);
    final conductor = sesion?.conductorBus;
    final ruta = _rutaSeleccionada;
    final validacionTurno = ruta == null
        ? null
        : ValidadorTurnoConductor.evaluar(
            turnos: _turnos,
            duracionEstimadaMin: ruta.duracionEstimadaMin,
            ahora: _ahora,
          );

    return Theme(
      data: TemaBusveeret.cabinaOscura,
      child: Builder(
        builder: (context) {
          final tema = Theme.of(context);
          final enRuta = _viajeActivo != null;

          return Scaffold(
            backgroundColor: tema.scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 22,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        EncabezadoMarcaBusveeret(
                          accionDerecha: InsigniaEstado(
                            texto: enRuta ? 'Transmitiendo GPS' : 'En espera',
                            tono: enRuta
                                ? TonoInsigniaEstado.activo
                                : TonoInsigniaEstado.pendiente,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          enRuta ? 'Ruta en curso' : 'Cabina de turno',
                          style: tema.textTheme.displaySmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${conductor?.nombre ?? 'Conductor Bus'} · ${conductor?.codigoEmpresa ?? 'BUS-A1B2C3'}',
                          style: tema.textTheme.bodyLarge?.copyWith(
                            color: tema.textTheme.bodyMedium?.color,
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (_error != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: ColoresBusveeret.alertaRojaCabina
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: ColoresBusveeret.alertaRojaCabina,
                              ),
                            ),
                            child: Text(
                              _error!,
                              style: tema.textTheme.bodyMedium?.copyWith(
                                color: ColoresBusveeret.tintaClara,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (_cargando) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 32),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        ] else if (enRuta) ...[
                          _construirCabinaActiva(context, ruta),
                        ] else ...[
                          _construirSelectorInicioRuta(
                            context,
                            ruta,
                            validacionTurno,
                          ),
                        ],
                        const SizedBox(height: 26),
                        BotonAccionBusveeret(
                          etiqueta: 'Cerrar sesión',
                          variante: VarianteBotonBusveeret.secundario,
                          icono: Icons.logout_rounded,
                          alPresionar: () async {
                            await ref
                                .read(proveedorSesion.notifier)
                                .cerrarSesion();
                            if (context.mounted) {
                              context.go(RutasApp.acceso);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _construirSelectorInicioRuta(
    BuildContext context,
    RutaBus? ruta,
    ResultadoValidacionTurno? validacion,
  ) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Selecciona tu ruta asignada', style: tema.textTheme.titleMedium),
        const SizedBox(height: 10),
        for (final opcion in _rutas) ...[
          GestureDetector(
            onTap: () => setState(() => _rutaSeleccionadaId = opcion.id),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ColoresBusveeret.superficieCabina,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: opcion.id == _rutaSeleccionadaId
                      ? ColoresBusveeret.rutaCianCabina
                      : ColoresBusveeret.bordeCabina,
                  width: opcion.id == _rutaSeleccionadaId ? 1.8 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(opcion.nombre, style: tema.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    '${opcion.origen} a ${opcion.destino} · ${opcion.duracionEstimadaMin} min estimados',
                    style: tema.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ],
        if (validacion != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ColoresBusveeret.superficieCabina,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: validacion.permitido
                    ? ColoresBusveeret.operacionVerde
                    : ColoresBusveeret.turnoAmbarCabina,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InsigniaEstado(
                  texto: validacion.permitido
                      ? 'Horario autorizado'
                      : 'Inicio bloqueado por horario',
                  tono: validacion.permitido
                      ? TonoInsigniaEstado.activo
                      : TonoInsigniaEstado.pendiente,
                ),
                const SizedBox(height: 8),
                Text(validacion.mensaje, style: tema.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        BotonAccionBusveeret(
          etiqueta: 'Iniciar ruta',
          icono: Icons.play_arrow_rounded,
          cargando: _procesando,
          alPresionar:
              ruta != null && (validacion?.permitido ?? false) ? _iniciarRuta : null,
        ),
      ],
    );
  }

  Widget _construirCabinaActiva(BuildContext context, RutaBus? ruta) {
    final tema = Theme.of(context);
    final viaje = _viajeActivo!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MapaBusveeretOsm(
          centro: CoordenadaGeo(
            latitud: viaje.latitud,
            longitud: viaje.longitud,
          ),
          rutaResaltada: ruta?.geometriaVigente ?? const [],
          paradas: ruta != null && ruta.usaParadas ? ruta.paradas : const [],
          buses: [
            MarcadorBusMapa(
              viajeId: viaje.id,
              etiqueta: 'Tu bus',
              coordenada: CoordenadaGeo(
                latitud: viaje.latitud,
                longitud: viaje.longitud,
              ),
              seleccionado: true,
            ),
          ],
          altura: 220,
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ColoresBusveeret.superficieCabina,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ColoresBusveeret.bordeCabina),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Velocidad', style: tema.textTheme.bodyMedium),
                    Text(
                      '${viaje.velocidadKmh.toStringAsFixed(0)} km/h',
                      style: TipografiaBusveeret.credencialTabular(
                        color: ColoresBusveeret.rutaCianCabina,
                        tamano: 22,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pulsos GTFS-RT', style: tema.textTheme.bodyMedium),
                    Text(
                      '$_pulsosEnviados',
                      style: TipografiaBusveeret.credencialTabular(
                        color: ColoresBusveeret.tintaClara,
                        tamano: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_ultimaAnomaliaReportada != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: ColoresBusveeret.turnoAmbarCabina.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ColoresBusveeret.turnoAmbarCabina),
            ),
            child: Text(
              'Alerta activa en ruta: ${_ultimaAnomaliaReportada!.etiquetaTipo}',
              style: tema.textTheme.bodyMedium?.copyWith(
                color: ColoresBusveeret.tintaClara,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        BotonAccionBusveeret(
          etiqueta: 'Reportar anomalía en ruta',
          variante: VarianteBotonBusveeret.secundario,
          icono: Icons.warning_amber_rounded,
          cargando: _procesando,
          alPresionar: _abrirSelectorAnomalia,
        ),
        const SizedBox(height: 12),
        BotonAccionBusveeret(
          etiqueta: 'Emitir pulso GPS ahora',
          variante: VarianteBotonBusveeret.secundario,
          icono: Icons.my_location_rounded,
          cargando: _procesando,
          alPresionar: _emitirPulsoGps,
        ),
        const SizedBox(height: 12),
        BotonAccionBusveeret(
          etiqueta: 'Finalizar ruta',
          variante: VarianteBotonBusveeret.peligro,
          icono: Icons.stop_circle_outlined,
          cargando: _procesando,
          alPresionar: _finalizarRuta,
        ),
      ],
    );
  }
}
