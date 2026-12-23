import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../dominio/pulso_ruta.dart';
import 'mapa_flota_empresa.dart';
import 'movimiento_empresa.dart';

/// Cada ruta estirada en una línea recta con sus buses avanzando en vivo.
///
/// Muestra lo que en un mapa cuesta ver: buses pegados, huecos y desvíos sin
/// avisar.
class PulsoRutas extends StatefulWidget {
  const PulsoRutas({
    super.key,
    required this.viajes,
    required this.rutas,
    required this.conductores,
    required this.ahora,
    required this.alSeleccionar,
    this.seleccionadoId,
  });

  /// Rutas visibles antes de "Ver todas".
  static const int visibles = 3;

  final List<ViajeBusActivo> viajes;
  final List<RutaBus> rutas;
  final List<ConductorBus> conductores;
  final DateTime ahora;
  final ValueChanged<String> alSeleccionar;
  final String? seleccionadoId;

  @override
  State<PulsoRutas> createState() => _PulsoRutasState();
}

class _PulsoRutasState extends State<PulsoRutas> {
  bool _todas = false;

  @override
  Widget build(BuildContext context) {
    final pulsos = PulsoRuta.deLaFlota(
      widget.rutas,
      widget.viajes,
      sinSenal: (v) => EtiquetasFlota.sinSenal(v, widget.ahora),
    );
    if (pulsos.isEmpty) return const SizedBox.shrink();

    final tema = Theme.of(context);
    final nombres = {for (final c in widget.conductores) c.id: c.nombre};
    final mostrados = _todas ? pulsos : pulsos.take(PulsoRutas.visibles);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Pulso de las rutas', style: tema.textTheme.titleMedium),
          for (final pulso in mostrados)
            _TarjetaPulso(
              key: ValueKey('pulso-${pulso.ruta.id}'),
              pulso: pulso,
              nombres: nombres,
              seleccionadoId: widget.seleccionadoId,
              alSeleccionar: widget.alSeleccionar,
            ),
          if (pulsos.length > PulsoRutas.visibles)
            TextButton(
              onPressed: () => setState(() => _todas = !_todas),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: Text(
                _todas ? 'Ver menos' : 'Ver las ${pulsos.length} rutas',
              ),
            ),
        ],
      ),
    );
  }
}

class _TarjetaPulso extends StatelessWidget {
  const _TarjetaPulso({
    super.key,
    required this.pulso,
    required this.nombres,
    required this.seleccionadoId,
    required this.alSeleccionar,
  });

  final PulsoRuta pulso;
  final Map<String, String> nombres;
  final String? seleccionadoId;
  final ValueChanged<String> alSeleccionar;

  String _nombre(BusEnPulso bus) {
    final completo = nombres[bus.viaje.conductorId];
    return completo == null ? 'Un bus' : completo.trim().split(' ').first;
  }

  static String _distancia(double metros) => metros < 1000
      ? '${(metros / 10).round() * 10} m'
      : '${(metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final suave = tema.textTheme.labelMedium?.copyWith(
      color: tema.textTheme.bodyMedium?.color,
    );
    final cantidad = pulso.buses.length;
    final separacion = pulso.mayorSeparacion;
    final avisos = [
      for (final p in pulso.pegados)
        '${_nombre(p.atras)} va a ${_distancia(p.metros)} de '
            '${_nombre(p.adelante)}: van pegados.',
      for (final b in pulso.fueraDeRuta)
        '${_nombre(b)} se alejó del recorrido.',
    ];

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: avisos.isEmpty
              ? tema.colorScheme.outline
              : ColoresBusveeret.turnoAmbar.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  EtiquetasFlota.codigoRuta(pulso.ruta.nombre),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TipografiaBusveeret.credencialTabular(
                    color: tema.colorScheme.onSurface,
                    tamano: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  separacion == null
                      ? '$cantidad ${cantidad == 1 ? 'bus' : 'buses'}'
                      : '$cantidad buses · mayor hueco ${_distancia(separacion).replaceAll(' ', '\u00A0')}',
                  textAlign: TextAlign.end,
                  style: suave,
                ),
              ),
            ],
          ),
          _LineaPulso(
            pulso: pulso,
            nombre: _nombre,
            seleccionadoId: seleccionadoId,
            alSeleccionar: alSeleccionar,
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  pulso.ruta.origen,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: suave,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  pulso.ruta.destino,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: suave,
                ),
              ),
            ],
          ),
          for (final aviso in avisos)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: ColoresBusveeret.turnoAmbar,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        aviso,
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: tema.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LineaPulso extends StatelessWidget {
  const _LineaPulso({
    required this.pulso,
    required this.nombre,
    required this.seleccionadoId,
    required this.alSeleccionar,
  });

  static const double _alto = 96;
  static const double _toque = 48;

  /// Los datos llegan cada segundo o más: el recorrido entre dos posiciones
  /// se hace a velocidad constante para que el bus no dé saltos.
  static const Duration _desliz = Duration(milliseconds: 900);

  final PulsoRuta pulso;
  final String Function(BusEnPulso bus) nombre;
  final String? seleccionadoId;
  final ValueChanged<String> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final conflicto = {
      for (final p in pulso.pegados) ...[p.atras.viaje.id, p.adelante.viaje.id],
      for (final b in pulso.fueraDeRuta) b.viaje.id,
    };
    return SizedBox(
      height: _alto,
      child: LayoutBuilder(
        builder: (context, medidas) {
          final util = medidas.maxWidth - _toque;
          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _PintorLinea(
                    paradas: pulso.paradas,
                    pegados: [
                      for (final p in pulso.pegados)
                        (desde: p.atras.avance, hasta: p.adelante.avance),
                    ],
                    margen: _toque / 2,
                    linea: tema.colorScheme.outline,
                    fondo: tema.colorScheme.surface,
                    parada: tema.textTheme.bodyMedium?.color ?? Colors.grey,
                  ),
                ),
              ),
              for (final bus in pulso.buses)
                TweenAnimationBuilder<double>(
                  key: ValueKey(bus.viaje.id),
                  tween: Tween(end: bus.avance),
                  duration: MovimientoEmpresa.duracion(context, _desliz),
                  builder: (context, avance, hijo) => Transform.translate(
                    offset: Offset(
                      avance * util,
                      bus.deVuelta ? _alto / 2 : _alto / 2 - _toque,
                    ),
                    child: hijo,
                  ),
                  child: _MarcaBus(
                    bus: bus,
                    nombre: nombre(bus),
                    enConflicto: conflicto.contains(bus.viaje.id),
                    seleccionado: bus.viaje.id == seleccionadoId,
                    alTocar: () => alSeleccionar(bus.viaje.id),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MarcaBus extends StatelessWidget {
  const _MarcaBus({
    required this.bus,
    required this.nombre,
    required this.enConflicto,
    required this.seleccionado,
    required this.alTocar,
  });

  final BusEnPulso bus;
  final String nombre;
  final bool enConflicto;
  final bool seleccionado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final color = bus.sinSenal
        ? ColoresBusveeret.tintaClaraSecundaria
        : enConflicto
        ? ColoresBusveeret.turnoAmbar
        : ColoresBusveeret.operacionVerde;
    // La estela crece con la velocidad: 0 km/h no deja estela.
    final estela = bus.sinSenal
        ? 0.0
        : (bus.viaje.velocidadKmh.clamp(0, 60) / 60) * 46;
    final porcentaje = (bus.avance * 100).round();

    return Semantics(
      button: true,
      selected: seleccionado,
      label:
          'Bus de $nombre, $porcentaje por ciento del recorrido, '
          '${bus.deVuelta ? 'de vuelta' : 'de ida'}'
          '${bus.sinSenal ? ', sin señal' : ''}',
      excludeSemantics: true,
      onTap: alTocar,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: alTocar,
        child: PresionableEmpresa(
          child: SizedBox.square(
            dimension: _LineaPulso._toque,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: bus.deVuelta ? 24 : 24 - estela,
                  top: 20,
                  child: Container(
                    width: estela,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      gradient: LinearGradient(
                        begin: bus.deVuelta
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        end: bus.deVuelta
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        colors: [
                          color.withValues(alpha: 0),
                          color.withValues(alpha: 0.7),
                        ],
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: seleccionado
                          ? tema.colorScheme.onSurface
                          : tema.colorScheme.surface,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    bus.sinSenal
                        ? Icons.signal_wifi_off_rounded
                        : bus.deVuelta
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    size: bus.sinSenal ? 12 : 18,
                    color: ColoresBusveeret.asfalto,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

typedef _TramoPegado = ({double desde, double hasta});

class _PintorLinea extends CustomPainter {
  const _PintorLinea({
    required this.paradas,
    required this.pegados,
    required this.margen,
    required this.linea,
    required this.fondo,
    required this.parada,
  });

  final List<double> paradas;
  final List<_TramoPegado> pegados;
  final double margen;
  final Color linea;
  final Color fondo;
  final Color parada;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.height / 2;
    final util = size.width - margen * 2;
    double x(double avance) => margen + util * avance;

    canvas.drawLine(
      Offset(x(0), centro),
      Offset(x(1), centro),
      Paint()
        ..color = linea
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    final aviso = Paint()
      ..color = ColoresBusveeret.turnoAmbar
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final p in pegados) {
      canvas.drawLine(
        Offset(x(p.desde), centro),
        Offset(x(p.hasta), centro),
        aviso,
      );
    }
    for (final avance in paradas) {
      final punto = Offset(x(avance), centro);
      canvas
        ..drawCircle(punto, 3.5, Paint()..color = parada)
        ..drawCircle(punto, 1.8, Paint()..color = fondo);
    }
  }

  @override
  bool shouldRepaint(_PintorLinea anterior) => true;
}
