import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../../flota_bus/presentacion/widgets/mapa_busveeret_osm.dart';
import '../../../reportes_ia/modelos/modelos_reportes_ia.dart';
import 'indicador_fin_turno.dart';

/// Vista de la ruta en curso: mapa, indicadores, alerta activa y acciones del conductor.
class PanelRutaActiva extends StatelessWidget {
  const PanelRutaActiva({
    super.key,
    required this.viaje,
    required this.ruta,
    required this.pulsosEnviados,
    required this.ultimaAnomaliaReportada,
    required this.procesando,
    required this.actualizandoRuta,
    required this.obtenerAhora,
    required this.alActualizarRuta,
    required this.alReportarAnomalia,
    required this.alEmitirPulsoGps,
    required this.alFinalizarRuta,
  });

  final ViajeBusActivo viaje;
  final RutaBus? ruta;
  final int pulsosEnviados;
  final ReporteIncidente? ultimaAnomaliaReportada;
  final bool procesando;
  final bool actualizandoRuta;

  /// Reloj para el indicador de fin de turno (inyectable en pruebas).
  final DateTime Function() obtenerAhora;
  final VoidCallback alActualizarRuta;
  final VoidCallback alReportarAnomalia;
  final VoidCallback alEmitirPulsoGps;
  final VoidCallback alFinalizarRuta;

  @override
  Widget build(BuildContext context) {
    final posicionBus = CoordenadaGeo(
      latitud: viaje.latitud,
      longitud: viaje.longitud,
    );

    final paradas = ruta != null && ruta!.usaParadas
        ? ([...ruta!.paradas]..sort((a, b) => a.orden.compareTo(b.orden)))
        : const <ParadaBus>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ruta != null) ...[
          _EncabezadoRuta(ruta: ruta!),
          const SizedBox(height: 12),
        ],
        MapaBusveeretOsm(
          centro: posicionBus,
          rutaResaltada: ruta?.geometriaVigente ?? const [],
          paradas: ruta != null && ruta!.usaParadas ? ruta!.paradas : const [],
          buses: [
            MarcadorBusMapa(
              viajeId: viaje.id,
              etiqueta: 'Tu bus',
              coordenada: posicionBus,
              seleccionado: true,
            ),
          ],
          altura: 220,
        ),
        if (ruta != null && ruta!.tieneDesvioActivo) ...[
          const SizedBox(height: 12),
          _AvisoDesvioActivo(motivo: ruta!.desvioActivo!.motivo),
        ],
        const SizedBox(height: 16),
        IndicadorFinTurno(
          finTurno: viaje.finTurnoEn,
          obtenerAhora: obtenerAhora,
        ),
        const SizedBox(height: 12),
        _IndicadoresViaje(
          velocidadKmh: viaje.velocidadKmh,
          pulsosEnviados: pulsosEnviados,
        ),
        if (paradas.isNotEmpty) ...[
          const SizedBox(height: 12),
          ListaParadasRuta(paradas: paradas, posicionBus: posicionBus),
        ],
        if (ultimaAnomaliaReportada != null) ...[
          const SizedBox(height: 12),
          _AvisoAnomaliaActiva(anomalia: ultimaAnomaliaReportada!),
        ],
        const SizedBox(height: 14),
        BotonAccionBusveeret(
          etiqueta: 'Actualizar ruta',
          variante: VarianteBotonBusveeret.secundario,
          icono: Icons.alt_route_rounded,
          cargando: actualizandoRuta,
          alPresionar: alActualizarRuta,
        ),
        const SizedBox(height: 12),
        BotonAccionBusveeret(
          etiqueta: 'Reportar anomalía en ruta',
          variante: VarianteBotonBusveeret.secundario,
          icono: Icons.warning_amber_rounded,
          cargando: procesando,
          alPresionar: alReportarAnomalia,
        ),
        const SizedBox(height: 12),
        BotonAccionBusveeret(
          etiqueta: 'Enviar ubicación ahora',
          variante: VarianteBotonBusveeret.secundario,
          icono: Icons.my_location_rounded,
          cargando: procesando,
          alPresionar: alEmitirPulsoGps,
        ),
        const SizedBox(height: 12),
        BotonAccionBusveeret(
          etiqueta: 'Finalizar ruta',
          variante: VarianteBotonBusveeret.peligro,
          icono: Icons.stop_circle_outlined,
          cargando: procesando,
          alPresionar: alFinalizarRuta,
        ),
      ],
    );
  }
}

class _IndicadoresViaje extends StatelessWidget {
  const _IndicadoresViaje({
    required this.velocidadKmh,
    required this.pulsosEnviados,
  });

  final double velocidadKmh;
  final int pulsosEnviados;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ColoresBusveeret.superficieCabina,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresBusveeret.bordeCabina),
      ),
      child: Row(
        children: [
          Expanded(
            child: _Indicador(
              titulo: 'Velocidad',
              valor: '${velocidadKmh.toStringAsFixed(0)} km/h',
              color: ColoresBusveeret.rutaCianCabina,
            ),
          ),
          Expanded(
            child: _Indicador(
              titulo: 'Ubicaciones enviadas',
              valor: '$pulsosEnviados',
              color: ColoresBusveeret.tintaClara,
            ),
          ),
        ],
      ),
    );
  }
}

class _Indicador extends StatelessWidget {
  const _Indicador({
    required this.titulo,
    required this.valor,
    required this.color,
  });

  final String titulo;
  final String valor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: tema.textTheme.bodyMedium),
        Text(
          valor,
          style: TipografiaBusveeret.credencialTabular(
            color: color,
            tamano: 22,
          ),
        ),
      ],
    );
  }
}

class _AvisoAnomaliaActiva extends StatelessWidget {
  const _AvisoAnomaliaActiva({required this.anomalia});

  final ReporteIncidente anomalia;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoresBusveeret.turnoAmbarCabina.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresBusveeret.turnoAmbarCabina),
      ),
      child: Text(
        'Alerta activa en ruta: ${anomalia.etiquetaTipo}',
        style: tema.textTheme.bodyMedium?.copyWith(
          color: ColoresBusveeret.tintaClara,
        ),
      ),
    );
  }
}

class _AvisoDesvioActivo extends StatelessWidget {
  const _AvisoDesvioActivo({required this.motivo});

  final String motivo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoresBusveeret.rutaCianCabina.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresBusveeret.rutaCianCabina),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.alt_route_rounded,
            color: ColoresBusveeret.rutaCianCabina,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Desvío activo: $motivo. Sigue el trazado resaltado en el mapa.',
              style: tema.textTheme.bodyMedium?.copyWith(
                color: ColoresBusveeret.tintaClara,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EncabezadoRuta extends StatelessWidget {
  const _EncabezadoRuta({required this.ruta});

  final RutaBus ruta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(ruta.nombre, style: tema.textTheme.titleLarge),
        const SizedBox(height: 2),
        Text(
          '${ruta.origen} a ${ruta.destino}',
          style: tema.textTheme.bodyMedium,
        ),
      ],
    );
  }
}

/// Paradas autorizadas de la ruta en orden, marcando la más cercana al bus.
class ListaParadasRuta extends StatelessWidget {
  const ListaParadasRuta({
    super.key,
    required this.paradas,
    required this.posicionBus,
  });

  /// Paradas ya ordenadas por `orden`.
  final List<ParadaBus> paradas;
  final CoordenadaGeo posicionBus;

  /// Índice de la parada más cercana al bus (distancia plana; basta para comparar).
  int _indiceMasCercana() {
    var indice = 0;
    var mejor = double.infinity;
    for (var i = 0; i < paradas.length; i++) {
      final dLat = paradas[i].latitud - posicionBus.latitud;
      final dLon = paradas[i].longitud - posicionBus.longitud;
      final distancia = dLat * dLat + dLon * dLon;
      if (distancia < mejor) {
        mejor = distancia;
        indice = i;
      }
    }
    return indice;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final masCercana = _indiceMasCercana();

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: ColoresBusveeret.superficieCabina,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresBusveeret.bordeCabina),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Paradas autorizadas', style: tema.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (var i = 0; i < paradas.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(
                    i == masCercana
                        ? Icons.near_me_rounded
                        : Icons.circle_outlined,
                    size: i == masCercana ? 18 : 12,
                    color: i == masCercana
                        ? ColoresBusveeret.rutaCianCabina
                        : ColoresBusveeret.tintaClaraSecundaria,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      paradas[i].nombre,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: i == masCercana
                            ? ColoresBusveeret.tintaClara
                            : null,
                      ),
                    ),
                  ),
                  if (i == masCercana)
                    Text(
                      'Más cerca',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: ColoresBusveeret.rutaCianCabina,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
