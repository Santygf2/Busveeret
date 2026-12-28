import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../dominio/geometria_ruta.dart';
import 'aviso_empresa.dart';
import 'mapa_flota_empresa.dart';

/// Ficha del bus seleccionado en el mapa en vivo.
class FichaBusEmpresa extends StatelessWidget {
  const FichaBusEmpresa({
    super.key,
    required this.viaje,
    required this.ahora,
    required this.alCerrar,
    this.ruta,
    this.conductor,
  });

  /// Minutos antes del fin de turno en que se avisa en ámbar.
  static const int minutosAvisoFinTurno = 30;

  final ViajeBusActivo viaje;
  final RutaBus? ruta;
  final ConductorBus? conductor;
  final DateTime ahora;
  final VoidCallback alCerrar;

  /// El backend envía las horas en UTC; se muestran en la hora del celular.
  static String _hora(DateTime fecha) {
    final h = fecha.toLocal();
    return '${h.hour.toString().padLeft(2, '0')}:'
        '${h.minute.toString().padLeft(2, '0')}';
  }

  static String _duracion(Duration d) {
    final minutos = d.inMinutes;
    if (minutos < 60) return '$minutos min';
    return '${minutos ~/ 60} h ${minutos % 60} min';
  }

  static String _distancia(double metros) => metros < 1000
      ? '${(metros / 10).round() * 10} m'
      : '${(metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  String get _textoProximaParada {
    final r = ruta;
    if (r == null) return 'Sin datos de recorrido';
    if (!r.usaParadas) return 'Abordaje libre';
    final posicion = CoordenadaGeo(
      latitud: viaje.latitud,
      longitud: viaje.longitud,
    );
    final proxima = GeometriaRuta.proximaParada(
      posicion,
      r.geometriaVigente,
      r.paradas,
      deVuelta: GeometriaRuta.vaDeVuelta(
        posicion,
        viaje.rumboGrados,
        r.geometriaVigente,
      ),
    );
    if (proxima == null) return 'Llegando al final';
    return '${proxima.parada.nombre} · ${_distancia(proxima.metros)}';
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final sinSenal = EtiquetasFlota.sinSenal(viaje, ahora);
    final restanteTurno = viaje.finTurnoEn.difference(ahora);
    final turnoPorTerminar = restanteTurno.inMinutes < minutosAvisoFinTurno;
    final nombreRuta = ruta?.nombre ?? 'Ruta no encontrada';

    return Material(
      color: tema.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: sinSenal
              ? tema.colorScheme.outline
              : ColoresBusveeret.operacionVerde.withValues(alpha: 0.55),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: ColoresBusveeret.rutaCianFondo,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    EtiquetasFlota.codigoDe(ruta),
                    style: TipografiaBusveeret.credencialTabular(
                      color: ColoresBusveeret.rutaCian,
                      tamano: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    nombreRuta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar ficha',
                  onPressed: alCerrar,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Tooltip(
                    message: conductor?.nombre ?? viaje.conductorId,
                    child: Text(
                      conductor == null
                          ? 'Conductor ${viaje.conductorId}'
                          : '${conductor!.nombre} · C.C. ${conductor!.cedula}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: 8),
                  InsigniaEstado(
                    texto: sinSenal ? 'Sin señal' : 'Transmitiendo',
                    tono: sinSenal
                        ? TonoInsigniaEstado.pendiente
                        : TonoInsigniaEstado.activo,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: LayoutBuilder(
                builder: (context, restricciones) {
                  final ancho = (restricciones.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 12,
                    children: [
                      for (final dato in [
                        (
                          'Velocidad',
                          '${viaje.velocidadKmh.toStringAsFixed(0)} km/h',
                          false,
                        ),
                        (
                          'Rumbo',
                          GeometriaRuta.puntoCardinal(viaje.rumboGrados),
                          false,
                        ),
                        (
                          'En ruta desde',
                          '${_hora(viaje.iniciadoEn)} · ${_duracion(ahora.difference(viaje.iniciadoEn))}',
                          false,
                        ),
                        (
                          'Fin de turno',
                          restanteTurno.isNegative
                              ? '${_hora(viaje.finTurnoEn)} · vencido'
                              : '${_hora(viaje.finTurnoEn)} · en ${_duracion(restanteTurno)}',
                          turnoPorTerminar,
                        ),
                        ('Próxima parada', _textoProximaParada, false),
                        (
                          'Última señal',
                          EtiquetasFlota.haceCuanto(
                            viaje.ultimaActualizacion,
                            ahora,
                          ),
                          sinSenal,
                        ),
                      ])
                        SizedBox(
                          width: ancho,
                          child: _Dato(
                            etiqueta: dato.$1,
                            valor: dato.$2,
                            alerta: dato.$3,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (ruta?.tieneDesvioActivo == true) ...[
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: AvisoEmpresa(
                  texto:
                      'Va por el desvío: ${ruta!.desvioActivo?.motivo ?? 'desvío operativo'}.',
                  tono: TonoAvisoEmpresa.informativo,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({
    required this.etiqueta,
    required this.valor,
    required this.alerta,
  });

  final String etiqueta;
  final String valor;
  final bool alerta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: tema.textTheme.labelMedium?.copyWith(
            color: tema.textTheme.bodyMedium?.color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: tema.textTheme.bodyLarge?.copyWith(
            color: alerta
                ? ColoresBusveeret.turnoAmbar
                : tema.colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
