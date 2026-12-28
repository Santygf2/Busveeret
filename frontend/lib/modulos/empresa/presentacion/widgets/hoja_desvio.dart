import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../dominio/geometria_ruta.dart';
import 'movimiento_empresa.dart';
import 'trazado_ruta.dart';

/// Hoja para dibujar por dónde va el bus mientras dura un desvío.
///
/// Solo se marca el tramo que cambia: el resto del recorrido se conserva.
class HojaDesvio extends StatefulWidget {
  const HojaDesvio({
    super.key,
    required this.ruta,
    required this.etiquetaConfirmar,
    this.puntosIniciales = const [],
  });

  final RutaBus ruta;
  final String etiquetaConfirmar;
  final List<CoordenadaGeo> puntosIniciales;

  /// Devuelve los puntos marcados, o `null` si se cerró sin confirmar.
  static Future<List<CoordenadaGeo>?> mostrar(
    BuildContext context, {
    required RutaBus ruta,
    required String etiquetaConfirmar,
    List<CoordenadaGeo> puntosIniciales = const [],
  }) {
    return showModalBottomSheet<List<CoordenadaGeo>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => HojaDesvio(
        ruta: ruta,
        etiquetaConfirmar: etiquetaConfirmar,
        puntosIniciales: puntosIniciales,
      ),
    );
  }

  @override
  State<HojaDesvio> createState() => _HojaDesvioState();
}

class _HojaDesvioState extends State<HojaDesvio> {
  late List<CoordenadaGeo> _puntos = widget.puntosIniciales;
  bool _intentoConfirmar = false;

  String get _indicacion => switch (_puntos.length) {
    0 => 'Toca el punto donde el bus se sale de su ruta.',
    1 => 'Ahora toca por dónde pasa el desvío.',
    2 => 'Sigue marcando el desvío y termina donde vuelve a su ruta.',
    _ => 'Listo. Puedes agregar más puntos o usar este recorrido.',
  };

  /// Avisa a quién deja sin bus el desvío antes de publicarlo.
  String? _avisoParadas(List<CoordenadaGeo> desvio) {
    if (!widget.ruta.usaParadas) return null;
    final paradas = widget.ruta.paradas;
    final fuera = GeometriaRuta.paradasSinServicio(paradas, desvio);
    if (fuera.isEmpty) return null;
    if (fuera.length == paradas.length) {
      return 'El desvío no pasa por ninguna parada. Los pasajeros seguirán '
          'viendo las habituales: indica en el motivo dónde esperar.';
    }
    final nombres = fuera.map((p) => p.nombre).join(', ');
    return fuera.length == 1
        ? 'Queda sin servicio la parada $nombres.'
        : 'Quedan sin servicio ${fuera.length} paradas: $nombres.';
  }

  void _confirmar() {
    if (_puntos.length < GeometriaRuta.minimoPuntosDesvio) {
      setState(() => _intentoConfirmar = true);
      return;
    }
    Navigator.of(context).pop(_puntos);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final desvio = GeometriaRuta.empalmarDesvio(widget.ruta.geometria, _puntos);
    final avisoParadas = _avisoParadas(desvio);
    final falta =
        _intentoConfirmar && _puntos.length < GeometriaRuta.minimoPuntosDesvio;

    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Recorrido del desvío', style: tema.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                widget.ruta.nombre,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              Semantics(
                liveRegion: true,
                child: Text(
                  _indicacion,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: falta
                        ? tema.colorScheme.error
                        : tema.colorScheme.outline,
                  ),
                ),
                child: EditorDesvioRuta(
                  ruta: widget.ruta,
                  puntos: _puntos,
                  desvio: desvio,
                  alAgregarPunto: (p) =>
                      setState(() => _puntos = [..._puntos, p]),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      desvio.isEmpty
                          ? 'Ruta habitual: ${MedidasTrazado.longitudTexto(widget.ruta.geometria)}'
                          : 'Con desvío: ${MedidasTrazado.longitudTexto(desvio)} '
                                '(habitual ${MedidasTrazado.longitudTexto(widget.ruta.geometria)})',
                      style: tema.textTheme.labelMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Quitar último punto',
                    onPressed: _puntos.isEmpty
                        ? null
                        : () => setState(
                            () => _puntos = _puntos.sublist(
                              0,
                              _puntos.length - 1,
                            ),
                          ),
                    icon: const Icon(Icons.undo_rounded),
                  ),
                  IconButton(
                    tooltip: 'Borrar desvío',
                    onPressed: _puntos.isEmpty
                        ? null
                        : () => setState(() => _puntos = const []),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
              if (avisoParadas != null)
                Semantics(
                  liveRegion: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.wrong_location_outlined,
                        size: 18,
                        color: ColoresBusveeret.turnoAmbar,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          avisoParadas,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodyMedium?.copyWith(
                            color: tema.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (falta)
                Text(
                  'Marca al menos 3 puntos: dónde sale, por dónde pasa y dónde vuelve.',
                  style: tema.textTheme.labelMedium?.copyWith(
                    color: tema.colorScheme.error,
                  ),
                ),
              const SizedBox(height: 16),
              PresionableEmpresa(
                child: BotonAccionBusveeret(
                  etiqueta: widget.etiquetaConfirmar,
                  icono: Icons.check_rounded,
                  alPresionar: _confirmar,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
