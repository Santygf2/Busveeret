import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/barra_segmentada_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../../../flota_bus/datos/repositorio_flota_bus.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../../flota_bus/presentacion/widgets/mapa_busveeret_osm.dart';

enum _SeccionEmpresa {
  mapaVivo,
  conductores,
  rutas,
}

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
      _cargando = true;
      _error = null;
    });
    try {
      final repo = ref.read(proveedorRepositorioFlotaBus);
      final tablero = await repo.obtenerTableroFlota();
      final conductores = await repo.listarConductores();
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

  Future<void> _abrirDialogoNuevoConductor() async {
    final datos = await showDialog<
        ({String cedula, String nombre, String inicio, String fin})>(
      context: context,
      builder: (_) => const _DialogoNuevoConductor(),
    );
    if (datos == null) return;

    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await ref.read(proveedorRepositorioFlotaBus).crearConductor(
            cedula: datos.cedula,
            nombre: datos.nombre,
            horariosTurno: [
              TurnoHorario(horaInicio: datos.inicio, horaFin: datos.fin),
            ],
            rutaHabitualId: _rutas.isNotEmpty ? _rutas.first.id : null,
          );
      await _cargarTodo();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Conductor ${datos.nombre} registrado.')),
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

  Future<void> _desactivarConductor(ConductorBus conductor) async {
    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await ref
          .read(proveedorRepositorioFlotaBus)
          .desactivarConductor(conductor.id);
      await _cargarTodo();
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
    final datos = await showDialog<
        ({
          String nombre,
          String origen,
          String destino,
          int tarifa,
          int duracion,
          bool usaParadas,
        })>(
      context: context,
      builder: (_) => const _DialogoNuevaRuta(),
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

      await ref.read(proveedorRepositorioFlotaBus).crearRuta(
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ruta ${datos.nombre} creada.')),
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

  Future<void> _alternarDesvio(RutaBus ruta) async {
    final activar = !ruta.tieneDesvioActivo;
    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await ref.read(proveedorRepositorioFlotaBus).configurarDesvio(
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
                  if (_tablero != null) _FranjaContadoresFlota(tablero: _tablero!),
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
                      _SeccionEmpresa.mapaVivo => _construirMapaVivo(context),
                      _SeccionEmpresa.conductores =>
                        _construirConductores(context),
                      _SeccionEmpresa.rutas => _construirRutas(context),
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

  Widget _construirMapaVivo(BuildContext context) {
    final tema = Theme.of(context);
    final viajes = _tablero?.viajesActivos ?? const <ViajeBusActivo>[];
    final marcadores = viajes.map((v) {
      final ruta = _rutas.where((r) => r.id == v.rutaId);
      final nombre = ruta.isNotEmpty
          ? ruta.first.nombre.split(' ').take(2).join(' ')
          : v.rutaId;
      return MarcadorBusMapa(
        viajeId: v.id,
        etiqueta: nombre,
        coordenada: CoordenadaGeo(latitud: v.latitud, longitud: v.longitud),
      );
    }).toList();

    final rutaDestacada =
        _rutas.isNotEmpty ? _rutas.first.geometriaVigente : const <CoordenadaGeo>[];
    final paradasDestacadas =
        _rutas.isNotEmpty && _rutas.first.usaParadas ? _rutas.first.paradas : const <ParadaBus>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MapaBusveeretOsm(
          centro: const CoordenadaGeo(latitud: 3.4400, longitud: -76.5320),
          buses: marcadores,
          rutaResaltada: rutaDestacada,
          paradas: paradasDestacadas,
          altura: 250,
        ),
        const SizedBox(height: 16),
        Text(
          'Buses transmitiendo telemetría (${viajes.length})',
          style: tema.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (viajes.isEmpty)
          Text(
            'No hay buses en ruta en este momento.',
            style: tema.textTheme.bodyMedium,
          )
        else
          for (var i = 0; i < viajes.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Viaje ${viajes[i].id}',
                          style: tema.textTheme.titleMedium,
                        ),
                        Text(
                          'Ruta ${viajes[i].rutaId} · ${viajes[i].velocidadKmh.toStringAsFixed(0)} km/h',
                          style: tema.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const InsigniaEstado(
                    texto: 'En ruta',
                    tono: TonoInsigniaEstado.activo,
                  ),
                ],
              ),
            ),
            if (i < viajes.length - 1) const Divider(),
          ],
      ],
    );
  }

  Widget _construirConductores(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BotonAccionBusveeret(
          etiqueta: 'Registrar conductor',
          icono: Icons.person_add_alt_1_rounded,
          cargando: _procesando,
          alPresionar: _abrirDialogoNuevoConductor,
        ),
        const SizedBox(height: 16),
        const Divider(),
        for (var i = 0; i < _conductores.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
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
                      _conductores[i].nombre,
                      style: tema.textTheme.titleMedium,
                    ),
                    InsigniaEstado(
                      texto: _conductores[i].activo ? 'Activo' : 'Inactivo',
                      tono: _conductores[i].activo
                          ? TonoInsigniaEstado.activo
                          : TonoInsigniaEstado.alerta,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'C.C. ${_conductores[i].cedula} · Turno ${_conductores[i].horariosTurno.map((t) => t.etiqueta).join(', ')}',
                  style: tema.textTheme.bodyMedium,
                ),
                if (_conductores[i].activo) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _procesando
                          ? null
                          : () => _desactivarConductor(_conductores[i]),
                      child: const Text('Desactivar conductor'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (i < _conductores.length - 1) const Divider(),
        ],
      ],
    );
  }

  Widget _construirRutas(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BotonAccionBusveeret(
          etiqueta: 'Crear ruta de bus',
          icono: Icons.alt_route_rounded,
          cargando: _procesando,
          alPresionar: _abrirDialogoNuevaRuta,
        ),
        const SizedBox(height: 16),
        const Divider(),
        for (var i = 0; i < _rutas.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(_rutas[i].nombre, style: tema.textTheme.titleMedium),
                    InsigniaEstado(
                      texto: _rutas[i].tieneDesvioActivo
                          ? 'Desvío activo'
                          : (_rutas[i].usaParadas
                              ? 'Paradas oficiales'
                              : 'Abordaje libre'),
                      tono: _rutas[i].tieneDesvioActivo
                          ? TonoInsigniaEstado.pendiente
                          : TonoInsigniaEstado.informativo,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${_rutas[i].origen} a ${_rutas[i].destino} · ${ValidadoresFormulario.formatearCop(_rutas[i].tarifaCop)} · ${_rutas[i].duracionEstimadaMin} min',
                  style: tema.textTheme.bodyMedium,
                ),
                if (_rutas[i].tieneDesvioActivo &&
                    _rutas[i].desvioActivo != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Motivo desvío: ${_rutas[i].desvioActivo!.motivo}',
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: ColoresBusveeret.turnoAmbar,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                BotonAccionBusveeret(
                  etiqueta: _rutas[i].tieneDesvioActivo
                      ? 'Restaurar ruta habitual'
                      : 'Activar desvío temporal',
                  variante: VarianteBotonBusveeret.secundario,
                  cargando: _procesando,
                  alPresionar: () => _alternarDesvio(_rutas[i]),
                ),
              ],
            ),
          ),
          if (i < _rutas.length - 1) const Divider(),
        ],
      ],
    );
  }
}

class _FranjaContadoresFlota extends StatelessWidget {
  const _FranjaContadoresFlota({required this.tablero});

  final TableroFlota tablero;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Row(
        children: [
          Expanded(
            child: _DatoMetrica(
              etiqueta: 'En ruta',
              valor: '${tablero.conductoresEnRuta}',
              color: ColoresBusveeret.operacionVerde,
            ),
          ),
          Expanded(
            child: _DatoMetrica(
              etiqueta: 'Habilitados',
              valor: '${tablero.conductoresHabilitados}',
              color: tema.colorScheme.primary,
            ),
          ),
          Expanded(
            child: _DatoMetrica(
              etiqueta: 'Total flota',
              valor: '${tablero.totalConductores}',
              color: tema.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _DatoMetrica extends StatelessWidget {
  const _DatoMetrica({
    required this.etiqueta,
    required this.valor,
    required this.color,
  });

  final String etiqueta;
  final String valor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: tema.textTheme.bodyMedium),
        const SizedBox(height: 2),
        Text(
          valor,
          style: TipografiaBusveeret.credencialTabular(
            color: color,
            tamano: 24,
          ),
        ),
      ],
    );
  }
}

class _DialogoNuevoConductor extends StatefulWidget {
  const _DialogoNuevoConductor();

  @override
  State<_DialogoNuevoConductor> createState() => _DialogoNuevoConductorState();
}

class _DialogoNuevoConductorState extends State<_DialogoNuevoConductor> {
  final _llave = GlobalKey<FormState>();
  final _cedulaCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _inicioCtrl = TextEditingController(text: '06:00');
  final _finCtrl = TextEditingController(text: '14:00');

  @override
  void dispose() {
    _cedulaCtrl.dispose();
    _nombreCtrl.dispose();
    _inicioCtrl.dispose();
    _finCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Registrar conductor de bus'),
      content: SingleChildScrollView(
        child: Form(
          key: _llave,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CampoEntradaBusveeret(
                etiqueta: 'Cédula',
                controlador: _cedulaCtrl,
                tipoTeclado: TextInputType.number,
                usarCifrasTabulares: true,
                formateadores: [FilteringTextInputFormatter.digitsOnly],
                validador: ValidadoresFormulario.validarCedula,
              ),
              const SizedBox(height: 12),
              CampoEntradaBusveeret(
                etiqueta: 'Nombre completo',
                controlador: _nombreCtrl,
                validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                  v,
                  etiqueta: 'el nombre del conductor',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CampoEntradaBusveeret(
                      etiqueta: 'Inicio turno',
                      controlador: _inicioCtrl,
                      usarCifrasTabulares: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CampoEntradaBusveeret(
                      etiqueta: 'Fin turno',
                      controlador: _finCtrl,
                      usarCifrasTabulares: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (_llave.currentState?.validate() ?? false) {
              Navigator.of(context).pop((
                cedula: _cedulaCtrl.text.trim(),
                nombre: _nombreCtrl.text.trim(),
                inicio: _inicioCtrl.text.trim(),
                fin: _finCtrl.text.trim(),
              ));
            }
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _DialogoNuevaRuta extends StatefulWidget {
  const _DialogoNuevaRuta();

  @override
  State<_DialogoNuevaRuta> createState() => _DialogoNuevaRutaState();
}

class _DialogoNuevaRutaState extends State<_DialogoNuevaRuta> {
  final _llave = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _origenCtrl = TextEditingController();
  final _destinoCtrl = TextEditingController();
  final _tarifaCtrl = TextEditingController(text: '2900');
  final _duracionCtrl = TextEditingController(text: '45');
  bool _usaParadas = true;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _origenCtrl.dispose();
    _destinoCtrl.dispose();
    _tarifaCtrl.dispose();
    _duracionCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Crear ruta habitual'),
      content: SingleChildScrollView(
        child: Form(
          key: _llave,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CampoEntradaBusveeret(
                etiqueta: 'Nombre de la ruta',
                controlador: _nombreCtrl,
                textoSugerencia: 'Ruta T31 - Sur Norte',
                validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                  v,
                  etiqueta: 'el nombre de la ruta',
                ),
              ),
              const SizedBox(height: 10),
              CampoEntradaBusveeret(
                etiqueta: 'Origen',
                controlador: _origenCtrl,
                validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                  v,
                  etiqueta: 'el origen',
                ),
              ),
              const SizedBox(height: 10),
              CampoEntradaBusveeret(
                etiqueta: 'Destino',
                controlador: _destinoCtrl,
                validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                  v,
                  etiqueta: 'el destino',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: CampoEntradaBusveeret(
                      etiqueta: 'Tarifa COP',
                      controlador: _tarifaCtrl,
                      tipoTeclado: TextInputType.number,
                      usarCifrasTabulares: true,
                      formateadores: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CampoEntradaBusveeret(
                      etiqueta: 'Duración (min)',
                      controlador: _duracionCtrl,
                      tipoTeclado: TextInputType.number,
                      usarCifrasTabulares: true,
                      formateadores: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Usar paradas oficiales'),
                value: _usaParadas,
                onChanged: (v) => setState(() => _usaParadas = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (_llave.currentState?.validate() ?? false) {
              Navigator.of(context).pop((
                nombre: _nombreCtrl.text.trim(),
                origen: _origenCtrl.text.trim(),
                destino: _destinoCtrl.text.trim(),
                tarifa: int.tryParse(_tarifaCtrl.text) ?? 2900,
                duracion: int.tryParse(_duracionCtrl.text) ?? 45,
                usaParadas: _usaParadas,
              ));
            }
          },
          child: const Text('Crear ruta'),
        ),
      ],
    );
  }
}
