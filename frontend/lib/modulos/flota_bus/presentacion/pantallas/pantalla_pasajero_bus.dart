import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../datos/repositorio_flota_bus.dart';
import '../../dominio/motor_alertas_voz_bus.dart';
import '../../modelos/modelos_flota_bus.dart';
import '../widgets/mapa_busveeret_osm.dart';

/// Vista de Pasajero (Módulo Bus, Tarea 4.5):
/// - Mapa OpenStreetMap / MapLibre GL con ubicación actual.
/// - Buscador de destino y listado de buses compatibles en tiempo real.
/// - Ficha informativa con precio COP, empresa, ruta resaltada, paradas opcionales y ETA.
/// - Motor de alertas de voz pregrabada a los 5, 3 y <1 min sin repetición por bus.
class PantallaPasajeroBus extends ConsumerStatefulWidget {
  const PantallaPasajeroBus({
    super.key,
    this.motorVoz,
  });

  final MotorAlertasVozBus? motorVoz;

  @override
  ConsumerState<PantallaPasajeroBus> createState() =>
      _PantallaPasajeroBusState();
}

class _PantallaPasajeroBusState extends ConsumerState<PantallaPasajeroBus> {
  static const _ubicacionPasajero = CoordenadaGeo(
    latitud: 3.4320,
    longitud: -76.5340,
  );
  static const _destinoReferencia = CoordenadaGeo(
    latitud: 3.3750,
    longitud: -76.5330,
  );

  final _destinoCtrl = TextEditingController();
  late final MotorAlertasVozBus _motorVoz;

  List<FichaBusEnVivo> _buses = const [];
  String? _viajeSeleccionadoId;
  EventoAlertaVoz? _ultimaAlertaVoz;
  double? _etaSimuladoMin;
  bool _alertasVozActivas = true;
  bool _buscando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _motorVoz = widget.motorVoz ?? MotorAlertasVozBus();
    _buscarBuses();
  }

  @override
  void dispose() {
    _destinoCtrl.dispose();
    super.dispose();
  }

  FichaBusEnVivo? get _busSeleccionado {
    if (_viajeSeleccionadoId == null) return null;
    final coincidencia =
        _buses.where((b) => b.viaje.id == _viajeSeleccionadoId);
    return coincidencia.isEmpty ? null : coincidencia.first;
  }

  Future<void> _buscarBuses() async {
    setState(() {
      _buscando = true;
      _error = null;
    });

    try {
      final resultados = await ref
          .read(proveedorRepositorioFlotaBus)
          .buscarBusesPorDestino(
            latPasajero: _ubicacionPasajero.latitud,
            lonPasajero: _ubicacionPasajero.longitud,
            latDestino: _destinoReferencia.latitud,
            lonDestino: _destinoReferencia.longitud,
            textoDestino: _destinoCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _buses = resultados;
        if (resultados.isNotEmpty) {
          _viajeSeleccionadoId = resultados.first.viaje.id;
          _etaSimuladoMin = resultados.first.eta.etaMinutos;
        } else {
          _viajeSeleccionadoId = null;
          _etaSimuladoMin = null;
        }
      });
      if (resultados.isNotEmpty) {
        await _evaluarAlertaParaFicha(resultados.first, resultados.first.eta.etaMinutos);
      }
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _buscando = false);
      }
    }
  }

  Future<void> _seleccionarBus(String viajeId) async {
    final coincidencia = _buses.where((b) => b.viaje.id == viajeId);
    if (coincidencia.isEmpty) return;
    final ficha = coincidencia.first;
    setState(() {
      _viajeSeleccionadoId = ficha.viaje.id;
      _etaSimuladoMin = ficha.eta.etaMinutos;
    });
    await _evaluarAlertaParaFicha(ficha, ficha.eta.etaMinutos);
  }

  Future<void> _evaluarAlertaParaFicha(
    FichaBusEnVivo ficha,
    double etaMinutos,
  ) async {
    _motorVoz.habilitado = _alertasVozActivas;
    final evento = await _motorVoz.evaluarEta(
      viajeId: ficha.viaje.id,
      nombreRuta: ficha.nombreRuta,
      etaMinutos: etaMinutos,
    );
    if (evento != null && mounted) {
      setState(() => _ultimaAlertaVoz = evento);
    }
  }

  Future<void> _simularAcercamientoBus() async {
    final ficha = _busSeleccionado;
    if (ficha == null) return;
    final actual = _etaSimuladoMin ?? ficha.eta.etaMinutos;
    final siguiente = actual > 3.0
        ? 2.8
        : actual > 1.0
            ? 0.8
            : 0.5;
    setState(() => _etaSimuladoMin = siguiente);
    await _evaluarAlertaParaFicha(ficha, siguiente);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final seleccionado = _busSeleccionado;
    final etaMostrado = _etaSimuladoMin ?? seleccionado?.eta.etaMinutos;

    final marcadores = _buses
        .map(
          (f) => MarcadorBusMapa(
            viajeId: f.viaje.id,
            etiqueta: f.nombreRuta.split(' ').take(2).join(' '),
            coordenada: CoordenadaGeo(
              latitud: f.viaje.latitud,
              longitud: f.viaje.longitud,
            ),
            etaMinutos: f.viaje.id == seleccionado?.viaje.id
                ? etaMostrado
                : f.eta.etaMinutos,
            seleccionado: f.viaje.id == seleccionado?.viaje.id,
          ),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver al panel',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Buses en tiempo real'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: _alertasVozActivas ? 'Voz 5/3/1 min' : 'Voz pausada',
                      tono: _alertasVozActivas
                          ? TonoInsigniaEstado.activo
                          : TonoInsigniaEstado.informativo,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: CampoEntradaBusveeret(
                          etiqueta: '¿Hacia dónde vas?',
                          controlador: _destinoCtrl,
                          textoSugerencia: 'Ej. Universidades o Meléndez',
                          accionTeclado: TextInputAction.search,
                          alEnviar: (_) => _buscarBuses(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 54,
                        child: FilledButton(
                          onPressed: _buscando ? null : _buscarBuses,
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
                  const SizedBox(height: 16),
                  if (_ultimaAlertaVoz != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ColoresBusveeret.rutaCianFondo,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: ColoresBusveeret.rutaCian.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.volume_up_rounded,
                            color: ColoresBusveeret.rutaCian,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Alerta de voz: ${_ultimaAlertaVoz!.umbral.mensajeVoz}',
                              style: tema.textTheme.titleMedium?.copyWith(
                                color: ColoresBusveeret.tinta,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  MapaBusveeretOsm(
                    centro: _ubicacionPasajero,
                    ubicacionPasajero: _ubicacionPasajero,
                    buses: marcadores,
                    rutaResaltada:
                        seleccionado?.geometriaVigente ?? const [],
                    paradas: seleccionado != null && seleccionado.usaParadas
                        ? seleccionado.paradas
                        : const [],
                    alSeleccionarBus: _seleccionarBus,
                    altura: 250,
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Alertas de voz pregrabada (5, 3 y 1 min)'),
                    value: _alertasVozActivas,
                    onChanged: (v) {
                      setState(() => _alertasVozActivas = v);
                      _motorVoz.habilitado = v;
                    },
                  ),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: ColoresBusveeret.alertaRoja,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_buscando) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ] else if (seleccionado == null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Text(
                        'No encontramos buses activos hacia ese destino en este momento.',
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                  ] else ...[
                    const Divider(),
                    const SizedBox(height: 14),
                    _FichaDetalleBus(
                      ficha: seleccionado,
                      etaMinutos: etaMostrado ?? seleccionado.eta.etaMinutos,
                    ),
                    if (ConfiguracionEntorno.usarModoSimulado) ...[
                      const SizedBox(height: 14),
                      BotonAccionBusveeret(
                        etiqueta: 'Simular avance del bus (probar voz)',
                        variante: VarianteBotonBusveeret.secundario,
                        icono: Icons.record_voice_over_outlined,
                        alPresionar: _simularAcercamientoBus,
                      ),
                    ],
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

class _FichaDetalleBus extends StatelessWidget {
  const _FichaDetalleBus({
    required this.ficha,
    required this.etaMinutos,
  });

  final FichaBusEnVivo ficha;
  final double etaMinutos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final textoEta = etaMinutos <= 1.0
        ? '< 1 min'
        : '${etaMinutos.ceil()} min';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(ficha.nombreRuta, style: tema.textTheme.titleLarge),
            InsigniaEstado(
              texto: 'Llega en $textoEta',
              tono: TonoInsigniaEstado.activo,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${ficha.nombreEmpresa} · ${ficha.origen} a ${ficha.destino}',
          style: tema.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pasaje (efectivo)', style: tema.textTheme.bodyMedium),
                  Text(
                    ValidadoresFormulario.formatearCop(ficha.tarifaCop),
                    style: TipografiaBusveeret.credencialTabular(
                      color: ColoresBusveeret.tinta,
                      tamano: 20,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tiempo estimado', style: tema.textTheme.bodyMedium),
                  Text(
                    textoEta,
                    style: TipografiaBusveeret.credencialTabular(
                      color: ColoresBusveeret.rutaCian,
                      tamano: 20,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (ficha.tieneDesvioActivo && ficha.motivoDesvio != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: ColoresBusveeret.turnoAmbarFondo,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Desvío activo: ${ficha.motivoDesvio}',
              style: tema.textTheme.bodyMedium?.copyWith(
                color: ColoresBusveeret.turnoAmbar,
              ),
            ),
          ),
        ],
        if (ficha.usaParadas && ficha.paradas.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('Paradas autorizadas', style: tema.textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final parada in ficha.paradas)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${parada.orden}. ${parada.nombre}',
                style: tema.textTheme.bodyMedium,
              ),
            ),
        ],
      ],
    );
  }
}
