import 'dart:convert';

/// Estilo del mapa base de la cabina: calles de OpenStreetMap servidas por
/// OpenFreeMap (gratis y sin clave), con los colores oscuros de Busveeret.
abstract final class EstiloMapaCabina {
  static const String fuenteNormal = 'Noto Sans Regular';
  static const String fuenteNegrita = 'Noto Sans Bold';

  /// Primera capa de textos: la ruta se dibuja debajo para no tapar nombres.
  static const String primeraCapaTextos = 'nombres-vias';

  static const String _fuente = 'calles';

  static final String json = jsonEncode({
    'version': 8,
    'glyphs': 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
    'sources': {
      _fuente: {
        'type': 'vector',
        'url': 'https://tiles.openfreemap.org/planet',
      },
    },
    'layers': [
      {
        'id': 'fondo',
        'type': 'background',
        'paint': {'background-color': '#111820'},
      },
      _relleno('vegetacion', 'landcover', '#14231F', ['wood', 'grass']),
      {
        'id': 'parques',
        'type': 'fill',
        'source': _fuente,
        'source-layer': 'park',
        'paint': {'fill-color': '#152A23'},
      },
      {
        'id': 'agua',
        'type': 'fill',
        'source': _fuente,
        'source-layer': 'water',
        'paint': {'fill-color': '#10303D'},
      },
      {
        'id': 'rios',
        'type': 'line',
        'source': _fuente,
        'source-layer': 'waterway',
        'paint': {'line-color': '#10303D', 'line-width': 1.6},
      },
      {
        'id': 'edificios',
        'type': 'fill',
        'source': _fuente,
        'source-layer': 'building',
        'minzoom': 14,
        'maxzoom': 15,
        'paint': {'fill-color': '#18212B'},
      },
      _via('vias-menores', ['minor', 'service'], '#232F3C', 0.5, 5, 13),
      _via('vias-medias', ['tertiary', 'secondary'], '#2D3B4A', 0.8, 9, 10),
      _via(
        'vias-principales',
        ['primary', 'trunk', 'motorway'],
        '#3D4E61',
        1.4,
        13,
        5,
      ),
      // De cerca los edificios tienen altura: se nota en la vista inclinada.
      {
        'id': 'edificios-altura',
        'type': 'fill-extrusion',
        'source': _fuente,
        'source-layer': 'building',
        'minzoom': 15,
        'paint': {
          'fill-extrusion-color': '#223040',
          'fill-extrusion-height': [
            'coalesce',
            ['get', 'render_height'],
            6,
          ],
          'fill-extrusion-base': [
            'coalesce',
            ['get', 'render_min_height'],
            0,
          ],
          'fill-extrusion-opacity': 0.55,
        },
      },
      {
        'id': primeraCapaTextos,
        'type': 'symbol',
        'source': _fuente,
        'source-layer': 'transportation_name',
        'minzoom': 12,
        'layout': {
          'symbol-placement': 'line',
          'text-field': _nombre,
          'text-font': [fuenteNormal],
          'text-size': _porZoom(12, 10, 17, 14),
        },
        'paint': _tinta('#93A4B6'),
      },
      {
        'id': 'nombres-lugares',
        'type': 'symbol',
        'source': _fuente,
        'source-layer': 'place',
        'filter': [
          'match',
          ['get', 'class'],
          ['city', 'town', 'village', 'suburb', 'neighbourhood', 'quarter'],
          true,
          false,
        ],
        'layout': {
          'text-field': _nombre,
          'text-font': [fuenteNormal],
          'text-size': _porZoom(10, 11, 16, 14),
          'text-max-width': 7,
        },
        'paint': _tinta('#B6C3D0'),
      },
    ],
  });

  static const List<Object> _nombre = [
    'coalesce',
    ['get', 'name:es'],
    ['get', 'name'],
  ];

  static List<Object> _porZoom(num desde, num a, num hasta, num b) => [
    'interpolate',
    ['linear'],
    ['zoom'],
    desde,
    a,
    hasta,
    b,
  ];

  static Map<String, Object> _tinta(String color) => {
    'text-color': color,
    'text-halo-color': '#0F141A',
    'text-halo-width': 1.4,
  };

  static Map<String, Object> _relleno(
    String id,
    String capa,
    String color,
    List<String> clases,
  ) => {
    'id': id,
    'type': 'fill',
    'source': _fuente,
    'source-layer': capa,
    'filter': [
      'match',
      ['get', 'class'],
      clases,
      true,
      false,
    ],
    'paint': {'fill-color': color},
  };

  static Map<String, Object> _via(
    String id,
    List<String> clases,
    String color,
    double anchoLejos,
    double anchoCerca,
    int zoomMinimo,
  ) => {
    'id': id,
    'type': 'line',
    'source': _fuente,
    'source-layer': 'transportation',
    'minzoom': zoomMinimo,
    'filter': [
      'match',
      ['get', 'class'],
      clases,
      true,
      false,
    ],
    'layout': {'line-cap': 'round', 'line-join': 'round'},
    'paint': {
      'line-color': color,
      'line-width': _porZoom(10, anchoLejos, 17, anchoCerca),
    },
  };
}
