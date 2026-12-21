import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/widgets/barra_segmentada_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../../../flota_bus/datos/repositorio_flota_bus.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../datos/repositorio_conductores_empresa.dart';
import '../secciones/seccion_conductores.dart';
import '../secciones/seccion_mapa_vivo.dart';
import '../secciones/seccion_rutas.dart';
import '../widgets/dialogo_nueva_ruta.dart';
import '../widgets/franja_contadores_flota.dart';
import '../widgets/hoja_conductor.dart';

enum _SeccionEmpresa { mapaVivo, conductores, rutas }

/// Dashboard administrativo in-app de Empresa de Bus (Tarea 4.3).
///
/// Incluye conteo activos vs. totales, mapa OSM en tiempo real, CRUD de
/// conductores con turnos, y CRUD de rutas con paradas opcionales y desvíos.
class PantallaDashboardEmpresa extends ConsumerStatefulWidget {
  const PantallaDashboardEmpresa({super.key});

  @override
  ConsumerState<PantallaDashboardEmpresa> createState() =>
      _PantallaDashboardEmpresaState();
}

class _PantallaDashboardEmpresaState
    extends ConsumerState<PantallaDashboardEmpresa> {
  _SeccionEmpresa _seccion = _SeccionEmpresa.mapaVivo;

  TableroFlota? _tablero;
  List<ConductorBus> _conductores = const [];
  List<RutaBus> _rutas = const [];
  bool _cargando = true;
  bool _procesando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarTodo();
  }

  Future<void> _cargarTodo() async {
    setState(() {
      // Solo la primera carga muestra el indicador: las recargas conservan
      // la búsqueda y los filtros de la sección abierta.
      _cargando = _tablero == null;
      _error = null;
    });
    try {
      final repo = ref.read(proveedorRepositorioFlotaBus);
      final tablero = await repo.obtenerTableroFlota();
      final conductores = await ref
          .read(proveedorRepositorioConductoresEmpresa)
          .listar();
      final rutas = await repo.listarRutas();
      if (!mounted) return;
      setState(() {
        _tablero = tablero;
        _conductores = conductores;
        _rutas = rutas;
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

  void _avisar(String mensaje, {SnackBarAction? accion}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje), action: accion));
  }

  Future<void> _abrirHojaConductor([ConductorBus? conductor]) async {
    final repo = ref.read(proveedorRepositorioConductoresEmpresa);
    String? nombreGuardado;
    final guardado = await HojaConductor.mostrar(
      context,
      conductor: conductor,
      rutas: _rutas,
      alGuardar: (datos) async {
        if (conductor == null) {
          await repo.crear(
            cedula: datos.cedula,
            nombre: datos.nombre,
            turnos: datos.turnos,
            rutaHabitualId: datos.rutaHabitualId,
          );
        } else {
          await repo.actualizar(
            conductor: conductor,
            nombre: datos.nombre,
            turnos: datos.turnos,
            rutaHabitualId: datos.rutaHabitualId,
          );
        }
        nombreGuardado = datos.nombre;
      },
    );
    if (guardado != true || !mounted) return;
    await _cargarTodo();
    if (!mounted) return;
    _avisar(
      conductor == null
          ? 'Conductor $nombreGuardado registrado.'
          : 'Cambios de $nombreGuardado guardados.',
    );
  }

  Future<void> _cambiarEstadoConductor(
    ConductorBus conductor, {
    required bool activar,
    bool ofrecerDeshacer = true,
  }) async {
    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      final repo = ref.read(proveedorRepositorioConductoresEmpresa);
      final actualizado = activar
          ? await repo.reactivar(conductor)
          : await repo.desactivar(conductor);
      await _cargarTodo();
      if (!mounted) return;
      _avisar(
        activar
            ? '${conductor.nombre} puede volver a iniciar rutas.'
            : '${conductor.nombre} ya no puede iniciar rutas.',
        accion: ofrecerDeshacer
            ? SnackBarAction(
                label: 'Deshacer',
                onPressed: () => _cambiarEstadoConductor(
                  actualizado,
                  activar: !activar,
                  ofrecerDeshacer: false,
                ),
              )
            : null,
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

  Future<void> _abrirDialogoNuevaRuta() async {
    final datos = await showDialog<DatosNuevaRuta>(
      context: context,
      builder: (_) => const DialogoNuevaRuta(),
    );
    if (datos == null) return;

    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      const trazadoBase = [
        CoordenadaGeo(latitud: 3.4700, longitud: -76.5200),
        CoordenadaGeo(latitud: 3.4400, longitud: -76.5300),
        CoordenadaGeo(latitud: 3.3950, longitud: -76.5350),
      ];
      final paradas = datos.usaParadas
          ? [
              ParadaBus(
                nombre: 'Parada ${datos.origen}',
                latitud: 3.4700,
                longitud: -76.5200,
                orden: 1,
              ),
              ParadaBus(
                nombre: 'Parada ${datos.destino}',
                latitud: 3.3950,
                longitud: -76.5350,
                orden: 2,
              ),
            ]
          : const <ParadaBus>[];

      await ref
          .read(proveedorRepositorioFlotaBus)
          .crearRuta(
            nombre: datos.nombre,
            origen: datos.origen,
            destino: datos.destino,
            tarifaCop: datos.tarifa,
            duracionEstimadaMin: datos.duracion,
            usaParadas: datos.usaParadas,
            geometria: trazadoBase,
            paradas: paradas,
          );
      await _cargarTodo();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Ruta ${datos.nombre} creada.')));
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesando = false);
      }
    }
  }

  Future<void> _alternarDesvio(RutaBus ruta) async {
    final activar = !ruta.tieneDesvioActivo;
    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await ref
          .read(proveedorRepositorioFlotaBus)
          .configurarDesvio(
            rutaId: ruta.id,
            activo: activar,
            motivo: activar ? 'Cierre vial por evento urbano' : '',
          );
      await _cargarTodo();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            activar
                ? 'Desvío temporal publicado en ${ruta.nombre}.'
                : 'Ruta habitual restaurada en ${ruta.nombre}.',
          ),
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
    final tema = Theme.of(context);
    final sesion = ref.watch(proveedorSesion);
    final codigoEmpresa = sesion?.empresa?.codigoEmpresa ?? 'BUS-A1B2C3';

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: codigoEmpresa,
                      tono: TonoInsigniaEstado.activo,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Panel de flota empresarial',
                    style: tema.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sesion?.empresa?.razonSocial ??
                        'Transportes del Valle S.A.S.',
                    style: tema.textTheme.bodyLarge?.copyWith(
                      color: tema.textTheme.bodyMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_tablero != null)
                    FranjaContadoresFlota(tablero: _tablero!),
                  const SizedBox(height: 18),
                  BarraSegmentadaBusveeret<_SeccionEmpresa>(
                    opciones: const [
                      OpcionSegmentada(
                        valor: _SeccionEmpresa.mapaVivo,
                        etiqueta: 'Mapa vivo',
                      ),
                      OpcionSegmentada(
                        valor: _SeccionEmpresa.conductores,
                        etiqueta: 'Conductores',
                      ),
                      OpcionSegmentada(
                        valor: _SeccionEmpresa.rutas,
                        etiqueta: 'Rutas',
                      ),
                    ],
                    valorSeleccionado: _seccion,
                    alSeleccionar: (s) => setState(() => _seccion = s),
                  ),
                  const SizedBox(height: 18),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: ColoresBusveeret.alertaRoja,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_cargando) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ] else ...[
                    switch (_seccion) {
                      _SeccionEmpresa.mapaVivo => SeccionMapaVivo(
                        viajes:
                            _tablero?.viajesActivos ?? const <ViajeBusActivo>[],
                        rutas: _rutas,
                      ),
                      _SeccionEmpresa.conductores => SeccionConductores(
                        conductores: _conductores,
                        rutas: _rutas,
                        procesando: _procesando,
                        alRegistrar: _abrirHojaConductor,
                        alEditar: _abrirHojaConductor,
                        alDesactivar: (c) =>
                            _cambiarEstadoConductor(c, activar: false),
                        alReactivar: (c) =>
                            _cambiarEstadoConductor(c, activar: true),
                      ),
                      _SeccionEmpresa.rutas => SeccionRutas(
                        rutas: _rutas,
                        procesando: _procesando,
                        alCrear: _abrirDialogoNuevaRuta,
                        alAlternarDesvio: _alternarDesvio,
                      ),
                    },
                  ],
                  const SizedBox(height: 26),
                  BotonAccionBusveeret(
                    etiqueta: 'Cerrar sesión',
                    variante: VarianteBotonBusveeret.secundario,
                    icono: Icons.logout_rounded,
                    alPresionar: () async {
                      await ref.read(proveedorSesion.notifier).cerrarSesion();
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
  }
}
