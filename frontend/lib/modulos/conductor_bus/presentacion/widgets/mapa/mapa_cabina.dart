import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/tema/colores_busveeret.dart';
import '../../../../flota_bus/modelos/modelos_flota_bus.dart';
import 'camara_cabina.dart';
import 'capa_calles_cabina.dart';
import 'datos_mapa_cabina.dart';
import 'dibujo_mapa_cabina.dart';

/// Mapa de la cabina: calles reales con la ruta, las paradas y el bus.
///
/// Mientras cargan las calles (o si no hay señal) se ve un croquis de la ruta.
class MapaCabina extends StatefulWidget {
  const MapaCabina({
    super.key,
    required this.trazado,
    required this.paradas,
    required this.posicionBus,
    required this.rumboGrados,
    this.altura = 260,
  });

  final List<CoordenadaGeo> trazado;

  /// Paradas ordenadas; vacía si la ruta no usa paradas.
  final List<ParadaBus> paradas;
  final CoordenadaGeo posicionBus;
  final double rumboGrados;

  /// Alto sin ampliar.
  final double altura;

  @override
  State<MapaCabina> createState() => _MapaCabinaState();
}

class _MapaCabinaState extends State<MapaCabina>
    with SingleTickerProviderStateMixin {
  late final AnimationController _avance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: 1,
  );
  late CoordenadaGeo _desde = widget.posicionBus;
  late double _rumboDesde = widget.rumboGrados;
  final bool _hayCalles = CapaCallesCabina.disponible;
  bool _callesListas = false;
  bool _ampliado = false;
  VistaMapaCabina _vista = VistaMapaCabina.conduccion;

  /// Cómo prefiere el conductor seguir al bus: inclinado o desde arriba.
  bool _inclinado = true;

  VistaMapaCabina get _vistaSeguimiento =>
      _inclinado ? VistaMapaCabina.conduccion : VistaMapaCabina.desdeArriba;

  /// Posición del bus en este instante, a mitad de camino si se está moviendo.
  CoordenadaGeo get _posicion {
    final t = Curves.easeInOut.transform(_avance.value);
    final hasta = widget.posicionBus;
    return CoordenadaGeo(
      latitud: lerpDouble(_desde.latitud, hasta.latitud, t)!,
      longitud: lerpDouble(_desde.longitud, hasta.longitud, t)!,
    );
  }

  /// Rumbo en este instante, girando siempre por el lado más corto.
  double get _rumbo => girarHacia(
    _rumboDesde,
    widget.rumboGrados,
    Curves.easeInOut.transform(_avance.value),
  );

  DatosMapaCabina _datosEn(CoordenadaGeo posicion) => DatosMapaCabina(
    trazado: widget.trazado,
    paradas: widget.paradas,
    posicionBus: posicion,
    rumboGrados: _rumbo,
  );

  @override
  void didUpdateWidget(MapaCabina anterior) {
    super.didUpdateWidget(anterior);
    final antes = anterior.posicionBus;
    final ahora = widget.posicionBus;
    if (antes.latitud == ahora.latitud &&
        antes.longitud == ahora.longitud &&
        anterior.rumboGrados == widget.rumboGrados) {
      return;
    }
    final t = Curves.easeInOut.transform(_avance.value);
    _rumboDesde = girarHacia(_rumboDesde, anterior.rumboGrados, t);
    _desde = CoordenadaGeo(
      latitud: lerpDouble(_desde.latitud, antes.latitud, t)!,
      longitud: lerpDouble(_desde.longitud, antes.longitud, t)!,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      _avance.value = 1;
    } else {
      _avance.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _avance.dispose();
    super.dispose();
  }

  Widget _botonSeguir() => _BotonMapa(
    icono: Icons.my_location_rounded,
    descripcion: 'Seguir mi bus',
    alPresionar: () => _cambiarVista(_vistaSeguimiento),
  );

  void _alternarInclinacion() {
    _inclinado = !_inclinado;
    _cambiarVista(_vistaSeguimiento);
  }

  void _cambiarVista(VistaMapaCabina vista) {
    if (_vista != vista) setState(() => _vista = vista);
  }

  /// Con el mapa ampliado la rueda del ratón acerca el mapa: se reserva el giro
  /// para que la página no se desplace a la vez.
  void _alGirarRueda(PointerSignalEvent evento) {
    if (_ampliado && _callesListas) {
      GestureBinding.instance.pointerSignalResolver.register(evento, (_) {});
    }
  }

  void _alternarAmpliado() {
    setState(() {
      _ampliado = !_ampliado;
      // Reducido no se puede arrastrar: vuelve a seguir al bus.
      if (!_ampliado && _vista == VistaMapaCabina.libre) {
        _vista = _vistaSeguimiento;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final proxima = _datosEn(widget.posicionBus).textoProximaParada;
    final altura = _ampliado
        ? (MediaQuery.sizeOf(context).height * 0.7).clamp(widget.altura, 680.0)
        : widget.altura;

    return Container(
      height: altura,
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ColoresBusveeret.bordeCabina),
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF111820),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              onPointerSignal: _alGirarRueda,
              child: Semantics(
                label: 'Mapa con la ubicación de tu bus',
                image: true,
                excludeSemantics: true,
                child: AnimatedBuilder(
                  animation: _avance,
                  builder: (context, _) {
                    final datos = _datosEn(_posicion);
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_hayCalles)
                          CapaCallesCabina(
                            datos: datos,
                            vista: _vista,
                            interactivo: _ampliado,
                            alCargar: () =>
                                setState(() => _callesListas = true),
                            alMoverConDedo: () =>
                                _cambiarVista(VistaMapaCabina.libre),
                          ),
                        if (!_callesListas)
                          ColoredBox(
                            color: const Color(0xFF111820),
                            child: CustomPaint(
                              painter: PintorCroquisRuta(datos),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          if (proxima != null)
            Positioned(
              left: 10,
              top: 10,
              right: 70,
              child: Align(
                alignment: Alignment.topLeft,
                child: _LetreroProximaParada(texto: proxima),
              ),
            ),
          Positioned(
            right: 10,
            top: 10,
            child: Column(
              children: [
                _BotonMapa(
                  icono: _ampliado
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  descripcion: _ampliado ? 'Reducir mapa' : 'Ampliar mapa',
                  alPresionar: _alternarAmpliado,
                ),
                if (_callesListas) ...[
                  const SizedBox(height: 8),
                  if (_vista != VistaMapaCabina.rutaCompleta)
                    _BotonMapa(
                      icono: Icons.route_rounded,
                      descripcion: 'Ver toda la ruta',
                      alPresionar: () =>
                          _cambiarVista(VistaMapaCabina.rutaCompleta),
                    )
                  else
                    _botonSeguir(),
                  const SizedBox(height: 8),
                  if (_vista == VistaMapaCabina.libre)
                    _botonSeguir()
                  else if (_vista.sigueAlBus)
                    _BotonMapa(
                      texto: _inclinado ? '2D' : '3D',
                      descripcion: _inclinado
                          ? 'Ver desde arriba'
                          : 'Vista de conducción',
                      alPresionar: _alternarInclinacion,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rumbo intermedio entre [desde] y [hasta] por el giro más corto (de 350° a
/// 10° pasa por 0°, no da toda la vuelta).
double girarHacia(double desde, double hasta, double t) {
  final giro = (hasta - desde + 540) % 360 - 180;
  return (desde + giro * t) % 360;
}

class _LetreroProximaParada extends StatelessWidget {
  const _LetreroProximaParada({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: ColoresBusveeret.superficieCabina.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresBusveeret.bordeCabina),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.near_me_rounded,
            size: 18,
            color: ColoresBusveeret.turnoAmbarCabina,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              texto,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: ColoresBusveeret.tintaClara,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotonMapa extends StatelessWidget {
  const _BotonMapa({
    this.icono,
    this.texto,
    required this.descripcion,
    required this.alPresionar,
  });

  final IconData? icono;

  /// Letras del botón cuando no lleva ícono.
  final String? texto;
  final String descripcion;
  final VoidCallback alPresionar;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: alPresionar,
      tooltip: descripcion,
      icon: texto == null
          ? Icon(icono, size: 24)
          : MediaQuery.withNoTextScaling(
              child: Text(
                texto!,
                style: const TextStyle(
                  color: ColoresBusveeret.tintaClara,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(48),
        foregroundColor: ColoresBusveeret.tintaClara,
        backgroundColor: ColoresBusveeret.superficieCabina.withValues(
          alpha: 0.94,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: ColoresBusveeret.bordeCabina),
        ),
      ),
    );
  }
}
