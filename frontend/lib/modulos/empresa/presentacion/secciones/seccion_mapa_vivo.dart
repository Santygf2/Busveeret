import 'package:material_ui/material_ui.dart';

import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../../flota_bus/presentacion/widgets/mapa_busveeret_osm.dart';

/// Pestaña "Mapa vivo" del panel de flota: mapa con buses y lista de viajes.
class SeccionMapaVivo extends StatelessWidget {
  const SeccionMapaVivo({super.key, required this.viajes, required this.rutas});

  final List<ViajeBusActivo> viajes;
  final List<RutaBus> rutas;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final marcadores = viajes.map((v) {
      final ruta = rutas.where((r) => r.id == v.rutaId);
      final nombre = ruta.isNotEmpty
          ? ruta.first.nombre.split(' ').take(2).join(' ')
          : v.rutaId;
      return MarcadorBusMapa(
        viajeId: v.id,
        etiqueta: nombre,
        coordenada: CoordenadaGeo(latitud: v.latitud, longitud: v.longitud),
      );
    }).toList();

    final rutaDestacada = rutas.isNotEmpty
        ? rutas.first.geometriaVigente
        : const <CoordenadaGeo>[];
    final paradasDestacadas = rutas.isNotEmpty && rutas.first.usaParadas
        ? rutas.first.paradas
        : const <ParadaBus>[];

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
}
