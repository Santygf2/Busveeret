import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
import '../../../particulares/datos/repositorio_particulares.dart';
import '../../../particulares/modelos/modelos_particulares.dart';

enum _SeccionConductorParticular {
  misRutas,
  publicarRuta,
}

/// Dashboard de Conductor Particular (Tarea 4.2):
/// - Publicar ruta en curso o programada con precio individual, capacidad y política de mascotas.
/// - Gestionar solicitudes entrantes (aceptar con descuento atómico, rechazar y descenso).
class PantallaConductorParticular extends ConsumerStatefulWidget {
  const PantallaConductorParticular({super.key});

  @override
  ConsumerState<PantallaConductorParticular> createState() =>
      _PantallaConductorParticularState();
}

class _PantallaConductorParticularState
    extends ConsumerState<PantallaConductorParticular> {
  _SeccionConductorParticular _seccion = _SeccionConductorParticular.misRutas;

  final _llavePublicar = GlobalKey<FormState>();
  final _origenCtrl = TextEditingController();
  final _destinoCtrl = TextEditingController();
  final _placaCtrl = TextEditingController(text: 'KLM456');
  final _precioCtrl = TextEditingController(text: '7000');
  final _capacidadCtrl = TextEditingController(text: '3');

  TipoRutaParticular _tipoRuta = TipoRutaParticular.enCurso;
  bool _aceptaMascotas = true;
  final Set<EspecieMascota> _especiesPermitidas = {
    EspecieMascota.perro,
    EspecieMascota.gato,
  };
  TamanoMascota _tamanoMaximo = TamanoMascota.mediano;

  List<RutaParticular> _rutas = const [];
  final Map<String, List<ReservaParticular>> _solicitudesPorRuta = {};
  bool _cargando = true;
  bool _procesando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarRutas();
  }

  @override
  void dispose() {
    _origenCtrl.dispose();
    _destinoCtrl.dispose();
    _placaCtrl.dispose();
    _precioCtrl.dispose();
    _capacidadCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarRutas() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final repo = ref.read(proveedorRepositorioParticulares);
      final rutas = await repo.listarMisRutasConductor();
      final mapa = <String, List<ReservaParticular>>{};
      for (final ruta in rutas) {
        mapa[ruta.id] = await repo.listarSolicitudesRuta(ruta.id);
      }
      if (!mounted) return;
      setState(() {
        _rutas = rutas;
        _solicitudesPorRuta
          ..clear()
          ..addAll(mapa);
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

  Future<void> _publicarRuta() async {
    if (!(_llavePublicar.currentState?.validate() ?? false)) return;

    final precio = int.tryParse(_precioCtrl.text) ?? 0;
    final capacidad = int.tryParse(_capacidadCtrl.text) ?? 1;
    final nombreConductor =
        ref.read(proveedorSesion)?.nombreVisible ?? 'Conductor Particular';

    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await ref.read(proveedorRepositorioParticulares).publicarRutaParticular(
            tipo: _tipoRuta,
            origenNombre: _origenCtrl.text,
            destinoNombre: _destinoCtrl.text,
            precioIndividualCop: precio,
            capacidadOfrecida: capacidad,
            politicaMascotas: PoliticaMascotas(
              aceptaMascotas: _aceptaMascotas,
              especiesPermitidas:
                  _aceptaMascotas ? _especiesPermitidas.toList() : const [],
              tamanoMaximo: _aceptaMascotas ? _tamanoMaximo : null,
            ),
            placaVehiculo: _placaCtrl.text,
            nombreConductor: nombreConductor,
            horaSalida: _tipoRuta == TipoRutaParticular.programada
                ? DateTime.now().add(const Duration(hours: 2))
                : null,
          );
      _origenCtrl.clear();
      _destinoCtrl.clear();
      await _cargarRutas();
      if (!mounted) return;
      setState(() => _seccion = _SeccionConductorParticular.misRutas);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ruta particular publicada.')),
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

  Future<void> _aceptarReserva(ReservaParticular reserva) async {
    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await ref
          .read(proveedorRepositorioParticulares)
          .aceptarReserva(reserva.id);
      await _cargarRutas();
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesando = false);
      }
    }
  }

  Future<void> _rechazarReserva(ReservaParticular reserva) async {
    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await ref
          .read(proveedorRepositorioParticulares)
          .rechazarReserva(reserva.id);
      await _cargarRutas();
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesando = false);
      }
    }
  }

  Future<void> _marcarDescenso(ReservaParticular reserva) async {
    setState(() {
      _procesando = true;
      _error = null;
    });
    try {
      await ref
          .read(proveedorRepositorioParticulares)
          .registrarDescenso(reserva.id);
      await _cargarRutas();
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

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Viajes particulares'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: 'Conductor particular',
                      tono: TonoInsigniaEstado.activo,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Gestiona tus rutas y cupos',
                    style: tema.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 16),
                  BarraSegmentadaBusveeret<_SeccionConductorParticular>(
                    opciones: const [
                      OpcionSegmentada(
                        valor: _SeccionConductorParticular.misRutas,
                        etiqueta: 'Mis rutas y cupos',
                      ),
                      OpcionSegmentada(
                        valor: _SeccionConductorParticular.publicarRuta,
                        etiqueta: 'Publicar ruta',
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
                  if (_cargando)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_seccion == _SeccionConductorParticular.misRutas)
                    _construirMisRutas(context)
                  else
                    _construirFormularioPublicar(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirMisRutas(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _rutas.length; i++) ...[
          _BloqueRutaConductor(
            ruta: _rutas[i],
            solicitudes: _solicitudesPorRuta[_rutas[i].id] ?? const [],
            procesando: _procesando,
            alAceptar: _aceptarReserva,
            alRechazar: _rechazarReserva,
            alMarcarDescenso: _marcarDescenso,
          ),
          if (i < _rutas.length - 1) const Divider(),
        ],
        if (_rutas.isEmpty)
          Text(
            'Aún no tienes rutas publicadas. Crea una en la pestaña Publicar ruta.',
            style: tema.textTheme.bodyMedium,
          ),
      ],
    );
  }

  Widget _construirFormularioPublicar(BuildContext context) {
    final tema = Theme.of(context);
    return Form(
      key: _llavePublicar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BarraSegmentadaBusveeret<TipoRutaParticular>(
            opciones: const [
              OpcionSegmentada(
                valor: TipoRutaParticular.enCurso,
                etiqueta: 'En curso ahora',
              ),
              OpcionSegmentada(
                valor: TipoRutaParticular.programada,
                etiqueta: 'Programada',
              ),
            ],
            valorSeleccionado: _tipoRuta,
            alSeleccionar: (t) => setState(() => _tipoRuta = t),
          ),
          const SizedBox(height: 14),
          CampoEntradaBusveeret(
            etiqueta: 'Origen',
            controlador: _origenCtrl,
            textoSugerencia: 'Ej. Chipichape',
            validador: (v) => ValidadoresFormulario.validarTextoRequerido(
              v,
              etiqueta: 'el origen',
            ),
          ),
          const SizedBox(height: 12),
          CampoEntradaBusveeret(
            etiqueta: 'Destino',
            controlador: _destinoCtrl,
            textoSugerencia: 'Ej. Universidades',
            validador: (v) => ValidadoresFormulario.validarTextoRequerido(
              v,
              etiqueta: 'el destino',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CampoEntradaBusveeret(
                  etiqueta: 'Placa',
                  controlador: _placaCtrl,
                  usarCifrasTabulares: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampoEntradaBusveeret(
                  etiqueta: 'Precio COP',
                  controlador: _precioCtrl,
                  tipoTeclado: TextInputType.number,
                  usarCifrasTabulares: true,
                  formateadores: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CampoEntradaBusveeret(
                  etiqueta: 'Cupos',
                  controlador: _capacidadCtrl,
                  tipoTeclado: TextInputType.number,
                  usarCifrasTabulares: true,
                  formateadores: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Admitir mascotas registradas'),
            value: _aceptaMascotas,
            onChanged: (v) => setState(() => _aceptaMascotas = v),
          ),
          if (_aceptaMascotas) ...[
            Text('Especies permitidas', style: tema.textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: EspecieMascota.values.map((especie) {
                final activa = _especiesPermitidas.contains(especie);
                return FilterChip(
                  label: Text(especie.etiqueta),
                  selected: activa,
                  onSelected: (sel) {
                    setState(() {
                      if (sel) {
                        _especiesPermitidas.add(especie);
                      } else {
                        _especiesPermitidas.remove(especie);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Text('Tamaño máximo', style: tema.textTheme.labelLarge),
            const SizedBox(height: 6),
            BarraSegmentadaBusveeret<TamanoMascota>(
              opciones: const [
                OpcionSegmentada(
                  valor: TamanoMascota.pequeno,
                  etiqueta: 'Pequeño',
                ),
                OpcionSegmentada(
                  valor: TamanoMascota.mediano,
                  etiqueta: 'Mediano',
                ),
                OpcionSegmentada(
                  valor: TamanoMascota.grande,
                  etiqueta: 'Grande',
                ),
              ],
              valorSeleccionado: _tamanoMaximo,
              alSeleccionar: (t) => setState(() => _tamanoMaximo = t),
            ),
          ],
          const SizedBox(height: 20),
          BotonAccionBusveeret(
            etiqueta: _tipoRuta == TipoRutaParticular.enCurso
                ? 'Publicar e iniciar ruta'
                : 'Programar ruta',
            icono: Icons.directions_car_outlined,
            cargando: _procesando,
            alPresionar: _publicarRuta,
          ),
        ],
      ),
    );
  }
}

class _BloqueRutaConductor extends StatelessWidget {
  const _BloqueRutaConductor({
    required this.ruta,
    required this.solicitudes,
    required this.procesando,
    required this.alAceptar,
    required this.alRechazar,
    required this.alMarcarDescenso,
  });

  final RutaParticular ruta;
  final List<ReservaParticular> solicitudes;
  final bool procesando;
  final ValueChanged<ReservaParticular> alAceptar;
  final ValueChanged<ReservaParticular> alRechazar;
  final ValueChanged<ReservaParticular> alMarcarDescenso;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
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
                texto: ruta.tipo.etiqueta,
                tono: ruta.tipo == TipoRutaParticular.enCurso
                    ? TonoInsigniaEstado.activo
                    : TonoInsigniaEstado.informativo,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Placa ${ruta.placaVehiculo} · ${ValidadoresFormulario.formatearCop(ruta.precioIndividualCop)} · ${ruta.politicaMascotas.resumenVisible}',
            style: tema.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Cupos disponibles: ${ruta.cuposDisponibles} / ${ruta.capacidadTotal}',
            style: TipografiaBusveeret.credencialTabular(
              color: ColoresBusveeret.rutaCian,
              tamano: 18,
            ),
          ),
          if (solicitudes.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final sol in solicitudes) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tema.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tema.colorScheme.outline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          'Solicitud ${sol.id} (${sol.cantidadPersonas} cupos)',
                          style: tema.textTheme.titleMedium,
                        ),
                        InsigniaEstado(
                          texto: sol.estado.etiqueta,
                          tono: sol.estado == EstadoReservaParticular.aceptada
                              ? TonoInsigniaEstado.activo
                              : sol.estado == EstadoReservaParticular.pendiente
                                  ? TonoInsigniaEstado.pendiente
                                  : TonoInsigniaEstado.informativo,
                        ),
                      ],
                    ),
                    if (sol.notaPasajero != null) ...[
                      const SizedBox(height: 4),
                      Text(sol.notaPasajero!, style: tema.textTheme.bodyMedium),
                    ],
                    if (sol.estado == EstadoReservaParticular.pendiente) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: BotonAccionBusveeret(
                              etiqueta: 'Aceptar',
                              cargando: procesando,
                              alPresionar: () => alAceptar(sol),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: BotonAccionBusveeret(
                              etiqueta: 'Rechazar',
                              variante: VarianteBotonBusveeret.peligro,
                              alPresionar:
                                  procesando ? null : () => alRechazar(sol),
                            ),
                          ),
                        ],
                      ),
                    ] else if (sol.estado ==
                        EstadoReservaParticular.aceptada) ...[
                      const SizedBox(height: 10),
                      BotonAccionBusveeret(
                        etiqueta: 'Registrar descenso (liberar cupos)',
                        variante: VarianteBotonBusveeret.secundario,
                        cargando: procesando,
                        alPresionar: () => alMarcarDescenso(sol),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
