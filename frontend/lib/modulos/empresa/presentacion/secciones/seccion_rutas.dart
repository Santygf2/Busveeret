import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../widgets/aviso_empresa.dart';
import '../../dominio/cobertura_ruta.dart';
import '../../dominio/geometria_ruta.dart';
import '../../dominio/texto_busqueda.dart';
import '../widgets/barra_cobertura.dart';
import '../widgets/filtros_empresa.dart';
import '../widgets/hoja_desvio.dart';
import '../widgets/movimiento_empresa.dart';
import '../widgets/trazado_ruta.dart';

enum FiltroRutas { todas, enServicio, conDesvio, sinConductor, conHuecos }

/// Pestaña "Rutas" del panel de flota: rutas, edición y desvíos temporales.
class SeccionRutas extends StatefulWidget {
  const SeccionRutas({
    super.key,
    required this.rutas,
    required this.conductores,
    required this.procesando,
    required this.alCrear,
    required this.alEditar,
    required this.alActivarDesvio,
    required this.alRestaurar,
    required this.viajes,
    required this.ahora,
    required this.filtro,
    required this.alFiltrar,
    required this.alVerEnMapa,
  });

  /// Buses en la calle ahora.
  final List<ViajeBusActivo> viajes;
  final DateTime ahora;
  final FiltroRutas filtro;
  final ValueChanged<FiltroRutas> alFiltrar;
  final ValueChanged<RutaBus> alVerEnMapa;
  final List<RutaBus> rutas;
  final List<ConductorBus> conductores;
  final bool procesando;
  final VoidCallback alCrear;
  final ValueChanged<RutaBus> alEditar;

  /// [puntos] es el tramo dibujado del desvío; vacío si no se dibujó.
  final void Function(RutaBus ruta, String motivo, List<CoordenadaGeo> puntos)
  alActivarDesvio;
  final ValueChanged<RutaBus> alRestaurar;

  @override
  State<SeccionRutas> createState() => _SeccionRutasState();
}

class _SeccionRutasState extends State<SeccionRutas> {
  final _busquedaCtrl = TextEditingController();

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final rutas = widget.rutas;
    final enCalle = <String, int>{};
    for (final v in widget.viajes) {
      enCalle[v.rutaId] = (enCalle[v.rutaId] ?? 0) + 1;
    }
    final coberturas = {
      for (final r in rutas)
        r.id: CoberturaRuta.leer(r, widget.conductores, widget.ahora),
    };
    bool cumple(RutaBus r, FiltroRutas filtro) => switch (filtro) {
      FiltroRutas.todas => true,
      FiltroRutas.enServicio => enCalle.containsKey(r.id),
      FiltroRutas.conDesvio => r.tieneDesvioActivo,
      FiltroRutas.sinConductor => coberturas[r.id]!.conductores == 0,
      FiltroRutas.conHuecos => coberturas[r.id]!.incompleta,
    };
    int contar(FiltroRutas f) => rutas.where((r) => cumple(r, f)).length;
    final visibles = [
      for (final r in rutas)
        if (cumple(r, widget.filtro) &&
            TextoBusqueda.coincide(_busquedaCtrl.text, [
              r.nombre,
              r.origen,
              r.destino,
              if (r.usaParadas)
                for (final p in r.paradas) p.nombre,
            ]))
          r,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PresionableEmpresa(
          child: BotonAccionBusveeret(
            etiqueta: 'Crear ruta de bus',
            icono: Icons.alt_route_rounded,
            cargando: widget.procesando,
            alPresionar: widget.alCrear,
          ),
        ),
        const SizedBox(height: 16),
        if (rutas.isNotEmpty) ...[
          BuscadorEmpresa(
            controlador: _busquedaCtrl,
            ayuda: 'Ruta, barrio o parada',
            alCambiar: () => setState(() {}),
          ),
          const SizedBox(height: 12),
          FiltrosEmpresa<FiltroRutas>(
            opciones: [
              for (final (filtro, nombre) in const [
                (FiltroRutas.todas, 'Todas'),
                (FiltroRutas.enServicio, 'Con buses ahora'),
                (FiltroRutas.conDesvio, 'Con desvío'),
                (FiltroRutas.sinConductor, 'Sin conductor'),
                (FiltroRutas.conHuecos, 'Horas sin cubrir'),
              ])
                if (filtro == FiltroRutas.todas ||
                    filtro == widget.filtro ||
                    contar(filtro) > 0)
                  (valor: filtro, nombre: nombre, cantidad: contar(filtro)),
            ],
            seleccionada: widget.filtro,
            alSeleccionar: widget.alFiltrar,
          ),
          const SizedBox(height: 14),
          if (visibles.isEmpty)
            SinResultadosEmpresa(
              icono: Icons.alt_route_rounded,
              texto: 'Ninguna ruta coincide con la búsqueda.',
              etiquetaLimpiar: 'Ver todas las rutas',
              alLimpiar: () {
                _busquedaCtrl.clear();
                setState(() {});
                widget.alFiltrar(FiltroRutas.todas);
              },
            ),
        ],
        if (rutas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Text(
              'Aún no tienes rutas. Crea la primera trazando su recorrido.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium,
            ),
          ),
        for (final ruta in visibles) ...[
          _FichaRuta(
            key: ValueKey(ruta.id),
            ruta: ruta,
            cobertura: coberturas[ruta.id]!,
            ahora: widget.ahora,
            busesAhora: enCalle[ruta.id] ?? 0,
            procesando: widget.procesando,
            alEditar: () => widget.alEditar(ruta),
            alVerEnMapa: () => widget.alVerEnMapa(ruta),
            alActivarDesvio: (motivo, puntos) =>
                widget.alActivarDesvio(ruta, motivo, puntos),
            alRestaurar: () => widget.alRestaurar(ruta),
          ),
          const SizedBox(height: 12),
        ],
        if (visibles.isNotEmpty && visibles.length < rutas.length)
          Text(
            'Mostrando ${visibles.length} de ${rutas.length}',
            textAlign: TextAlign.center,
            style: tema.textTheme.labelMedium,
          ),
      ],
    );
  }
}

class _FichaRuta extends StatefulWidget {
  const _FichaRuta({
    super.key,
    required this.ruta,
    required this.cobertura,
    required this.ahora,
    required this.busesAhora,
    required this.procesando,
    required this.alEditar,
    required this.alVerEnMapa,
    required this.alActivarDesvio,
    required this.alRestaurar,
  });

  final RutaBus ruta;
  final CoberturaRuta cobertura;
  final DateTime ahora;
  final int busesAhora;
  final bool procesando;
  final VoidCallback alEditar;
  final VoidCallback alVerEnMapa;
  final void Function(String motivo, List<CoordenadaGeo> puntos)
  alActivarDesvio;
  final VoidCallback alRestaurar;

  @override
  State<_FichaRuta> createState() => _FichaRutaState();
}

class _FichaRutaState extends State<_FichaRuta> {
  static const String _otroMotivo = 'Otro motivo';
  static const List<String> _motivos = [
    'Cierre vial por evento urbano',
    'Obras en la vía',
    'Accidente de tránsito',
    'Manifestación o bloqueo',
    'Ciclovía dominical',
    _otroMotivo,
  ];

  String _motivo = _motivos.first;
  final _otroCtrl = TextEditingController();
  String? _errorMotivo;
  List<CoordenadaGeo> _puntosDesvio = const [];

  @override
  void didUpdateWidget(_FichaRuta anterior) {
    super.didUpdateWidget(anterior);
    // Publicado o con la ruta cambiada, el dibujo pendiente ya no sirve.
    final cambioRuta =
        GeometriaRuta.longitudMetros(anterior.ruta.geometria) !=
        GeometriaRuta.longitudMetros(widget.ruta.geometria);
    if (widget.ruta.tieneDesvioActivo || cambioRuta) _puntosDesvio = const [];
  }

  Future<void> _dibujar() async {
    final puntos = await HojaDesvio.mostrar(
      context,
      ruta: widget.ruta,
      puntosIniciales: _puntosDesvio,
      etiquetaConfirmar: 'Usar este recorrido',
    );
    if (puntos != null && mounted) setState(() => _puntosDesvio = puntos);
  }

  @override
  void dispose() {
    _otroCtrl.dispose();
    super.dispose();
  }

  void _activar() {
    final motivo = _motivo == _otroMotivo ? _otroCtrl.text.trim() : _motivo;
    if (motivo.length < 4) {
      setState(() => _errorMotivo = 'Escribe el motivo para los pasajeros.');
      return;
    }
    setState(() => _errorMotivo = null);
    widget.alActivarDesvio(motivo, _puntosDesvio);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ruta = widget.ruta;
    final colorSecundario =
        tema.textTheme.bodyMedium?.color ?? tema.colorScheme.onSurface;

    return Material(
      color: tema.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: ruta.tieneDesvioActivo
              ? ColoresBusveeret.turnoAmbar.withValues(alpha: 0.55)
              : tema.colorScheme.outline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VistaTrazadoRuta(ruta: ruta),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: InsigniaEstado(
                texto: ruta.tieneDesvioActivo
                    ? 'Desvío activo'
                    : (ruta.usaParadas
                          ? 'Paradas oficiales'
                          : 'Abordaje libre'),
                tono: ruta.tieneDesvioActivo
                    ? TonoInsigniaEstado.pendiente
                    : TonoInsigniaEstado.informativo,
              ),
            ),
            const SizedBox(height: 8),
            Tooltip(
              message: ruta.nombre,
              child: Text(
                ruta.nombre,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${ruta.origen} → ${ruta.destino}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _Dato(
                  icono: Icons.payments_outlined,
                  texto: ValidadoresFormulario.formatearCop(ruta.tarifaCop),
                ),
                _Dato(
                  icono: Icons.schedule_rounded,
                  texto: '${ruta.duracionEstimadaMin} min',
                ),
                _Dato(
                  icono: Icons.straighten_rounded,
                  texto: MedidasTrazado.longitudTexto(ruta.geometria),
                ),
                if (ruta.usaParadas)
                  _Dato(
                    icono: Icons.place_outlined,
                    texto: ruta.paradas.length == 1
                        ? '1 parada'
                        : '${ruta.paradas.length} paradas',
                  ),
                _Dato(
                  icono: Icons.badge_outlined,
                  texto: widget.cobertura.conductores == 1
                      ? '1 conductor'
                      : '${widget.cobertura.conductores} conductores',
                  alerta: widget.cobertura.conductores == 0,
                ),
              ],
            ),
            if (widget.cobertura.conductores > 0) ...[
              const SizedBox(height: 14),
              BarraCobertura(cobertura: widget.cobertura, ahora: widget.ahora),
            ],
            const SizedBox(height: 14),
            if (ruta.tieneDesvioActivo) ...[
              AvisoEmpresa(
                texto:
                    'Motivo: ${_conPunto(ruta.desvioActivo?.motivo ?? 'Desvío operativo')} '
                    'Conductores y pasajeros ya ven el recorrido alterno.',
                tono: TonoAvisoEmpresa.informativo,
              ),
              const SizedBox(height: 10),
              BotonAccionBusveeret(
                etiqueta: 'Restaurar ruta habitual',
                variante: VarianteBotonBusveeret.secundario,
                icono: Icons.restore_rounded,
                cargando: widget.procesando,
                alPresionar: widget.alRestaurar,
              ),
            ] else ...[
              Text(
                'Motivo si hay desvío',
                style: tema.textTheme.labelMedium?.copyWith(
                  color: colorSecundario,
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _motivo,
                isExpanded: true,
                borderRadius: BorderRadius.circular(14),
                dropdownColor: tema.colorScheme.surface,
                decoration: const InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.report_outlined, size: 19),
                ),
                onChanged: widget.procesando
                    ? null
                    : (m) => setState(() {
                        _motivo = m ?? _motivos.first;
                        _errorMotivo = null;
                      }),
                items: [
                  for (final m in _motivos)
                    DropdownMenuItem(
                      value: m,
                      child: Text(
                        m,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
              if (_motivo == _otroMotivo) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _otroCtrl,
                  maxLength: 80,
                  decoration: InputDecoration(
                    hintText: 'Ej.: Partido en el Pascual Guerrero',
                    errorText: _errorMotivo,
                    isDense: true,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: widget.procesando ? null : _dibujar,
                  icon: Icon(
                    _puntosDesvio.isEmpty
                        ? Icons.draw_outlined
                        : Icons.check_circle_outline_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _puntosDesvio.isEmpty
                        ? 'Dibujar recorrido alterno'
                        : 'Recorrido alterno listo · '
                              '${MedidasTrazado.longitudTexto(GeometriaRuta.empalmarDesvio(ruta.geometria, _puntosDesvio))}',
                  ),
                ),
              ),
              const SizedBox(height: 6),
              BotonAccionBusveeret(
                etiqueta: 'Activar desvío temporal',
                variante: VarianteBotonBusveeret.secundario,
                icono: Icons.fork_right_rounded,
                cargando: widget.procesando,
                alPresionar: _activar,
              ),
            ],
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                if (widget.busesAhora > 0)
                  TextButton.icon(
                    onPressed: widget.alVerEnMapa,
                    icon: const Icon(Icons.my_location_rounded, size: 18),
                    label: Text(
                      widget.busesAhora == 1
                          ? 'Ver su bus'
                          : 'Ver sus ${widget.busesAhora} buses',
                    ),
                  ),
                TextButton.icon(
                  onPressed: widget.procesando ? null : widget.alEditar,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Editar ruta'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.texto, this.alerta = false});

  final IconData icono;
  final String texto;
  final bool alerta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final color = alerta
        ? ColoresBusveeret.turnoAmbar
        : (tema.textTheme.bodyMedium?.color ?? tema.colorScheme.onSurface);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              texto,
              style: TipografiaBusveeret.credencialTabular(
                color: alerta ? color : tema.colorScheme.onSurface,
                tamano: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cierra la frase con punto sin duplicarlo ("11 p. m." ya lo trae).
String _conPunto(String texto) {
  final limpio = texto.trim();
  return RegExp(r'[.!?…]$').hasMatch(limpio) ? limpio : '$limpio.';
}
