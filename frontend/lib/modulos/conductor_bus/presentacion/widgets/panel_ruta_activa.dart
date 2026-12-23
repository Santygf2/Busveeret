import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../../reportes_ia/modelos/modelos_reportes_ia.dart';
import 'boton_operacion_cabina.dart';
import 'indicador_fin_turno.dart';
import 'lista_paradas_ruta.dart';
import 'mapa/mapa_cabina.dart';
import 'refresco_periodico.dart';

/// Ancho disponible desde el que el panel se reparte en dos columnas.
const double anchoDosColumnas = 700;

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

    final alertas = [
      if (ruta != null && ruta!.tieneDesvioActivo)
        _AvisoDesvioActivo(motivo: ruta!.desvioActivo!.motivo),
      if (ultimaAnomaliaReportada != null)
        _AvisoAnomaliaActiva(anomalia: ultimaAnomaliaReportada!),
    ];
    final tiempos = [
      IndicadorFinTurno(finTurno: viaje.finTurnoEn, obtenerAhora: obtenerAhora),
      RefrescoPeriodico(
        constructor: (_) => _IndicadoresViaje(
          tiempoEnRuta: obtenerAhora().difference(viaje.iniciadoEn),
          velocidadKmh: viaje.velocidadKmh,
          pulsosEnviados: pulsosEnviados,
        ),
      ),
    ];
    final listaParadas = [
      if (paradas.isNotEmpty)
        ListaParadasRuta(
          paradas: paradas,
          trazado: ruta!.geometriaVigente,
          posicionBus: posicionBus,
        ),
    ];

    return LayoutBuilder(
      builder: (context, limites) {
        final enDosColumnas = limites.maxWidth >= anchoDosColumnas;
        final recorrido = [
          if (ruta != null) _EncabezadoRuta(ruta: ruta!),
          MapaCabina(
            trazado: ruta?.geometriaVigente ?? const [],
            paradas: paradas,
            posicionBus: posicionBus,
            rumboGrados: viaje.rumboGrados,
            altura: enDosColumnas ? 360 : 260,
          ),
        ];

        if (!enDosColumnas) {
          return _Bloques([
            ...recorrido,
            ...alertas,
            ...tiempos,
            ...listaParadas,
            _construirAcciones(),
          ]);
        }
        // Tablet u horizontal: el recorrido a un lado y los controles al otro.
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _Bloques([...recorrido, ...listaParadas])),
            const SizedBox(width: 24),
            Expanded(
              child: _Bloques([...alertas, ...tiempos, _construirAcciones()]),
            ),
          ],
        );
      },
    );
  }

  Widget _construirAcciones() {
    return Column(
      children: [
        BotonOperacionCabina(
          etiqueta: 'Reportar anomalía en ruta',
          icono: Icons.warning_amber_rounded,
          cargando: procesando,
          alPresionar: alReportarAnomalia,
        ),
        const SizedBox(height: 14),
        BotonOperacionCabina(
          etiqueta: 'Enviar ubicación ahora',
          icono: Icons.my_location_rounded,
          cargando: procesando,
          alPresionar: alEmitirPulsoGps,
        ),
        const SizedBox(height: 14),
        BotonOperacionCabina(
          etiqueta: 'Actualizar ruta',
          icono: Icons.alt_route_rounded,
          cargando: actualizandoRuta,
          alPresionar: alActualizarRuta,
        ),
        // Finalizar queda aparte de los demás para no tocarlo por error.
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Divider(color: ColoresBusveeret.bordeCabina, height: 1),
        ),
        BotonOperacionCabina(
          etiqueta: 'Finalizar ruta',
          tipo: TipoBotonCabina.peligro,
          icono: Icons.stop_circle_outlined,
          cargando: procesando,
          alPresionar: alFinalizarRuta,
        ),
      ],
    );
  }
}

/// Columna con la misma separación entre bloques.
class _Bloques extends StatelessWidget {
  const _Bloques(this.bloques);

  final List<Widget> bloques;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < bloques.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          bloques[i],
        ],
      ],
    );
  }
}

class _IndicadoresViaje extends StatelessWidget {
  const _IndicadoresViaje({
    required this.tiempoEnRuta,
    required this.velocidadKmh,
    required this.pulsosEnviados,
  });

  final Duration tiempoEnRuta;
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
      child: LayoutBuilder(
        builder: (context, limites) {
          // Con letra grande cada dato ocupa toda la fila para no cortarse.
          final letraGrande = MediaQuery.textScalerOf(context).scale(10) > 13;
          final ancho = letraGrande
              ? limites.maxWidth
              : (limites.maxWidth - 12) / 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final indicador in [
                _Indicador(
                  titulo: 'Tiempo en ruta',
                  valor: IndicadorFinTurno.formatearRestante(tiempoEnRuta),
                  color: ColoresBusveeret.tintaClara,
                ),
                _Indicador(
                  titulo: 'Velocidad',
                  valor: '${velocidadKmh.toStringAsFixed(0)} km/h',
                  color: ColoresBusveeret.rutaCianCabina,
                ),
                _Indicador(
                  titulo: 'Ubicaciones enviadas',
                  valor: '$pulsosEnviados',
                  color: ColoresBusveeret.tintaClara,
                ),
              ])
                SizedBox(width: ancho, child: indicador),
            ],
          );
        },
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
    return MergeSemantics(
      child: Column(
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
      ),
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
