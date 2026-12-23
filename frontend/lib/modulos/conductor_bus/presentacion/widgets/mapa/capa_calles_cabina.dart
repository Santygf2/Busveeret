import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../flota_bus/modelos/modelos_flota_bus.dart';
import 'camara_cabina.dart';
import 'datos_mapa_cabina.dart';
import 'dibujo_mapa_cabina.dart';
import 'estilo_mapa_cabina.dart';

/// Mapa de calles reales con la ruta, las paradas y el bus encima.
class CapaCallesCabina extends StatefulWidget {
  const CapaCallesCabina({
    super.key,
    required this.datos,
    required this.vista,
    required this.interactivo,
    required this.alCargar,
    required this.alMoverConDedo,
  });

  /// Hay mapa de calles en Android, iOS y web. En las pruebas automáticas no,
  /// porque no existe la vista nativa del mapa.
  static bool get disponible =>
      WidgetsBinding.instance is WidgetsFlutterBinding &&
      (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  final DatosMapaCabina datos;
  final VistaMapaCabina vista;

  /// Si es `false`, arrastrar sobre el mapa desplaza la página.
  final bool interactivo;
  final VoidCallback alCargar;
  final VoidCallback alMoverConDedo;

  @override
  State<CapaCallesCabina> createState() => _CapaCallesCabinaState();
}

class _CapaCallesCabinaState extends State<CapaCallesCabina> {
  static const _hecho = 'recorrido-hecho';
  static const _pendiente = 'recorrido-pendiente';
  static const _paradas = 'paradas';
  static const _bus = 'bus';
  static const _imagenBus = 'icono-bus';

  MapLibreMapController? _mapa;
  bool _listo = false;
  bool _enviando = false;
  bool _hayCambios = false;
  Timer? _esperaTamano;

  @override
  void dispose() {
    _esperaTamano?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(CapaCallesCabina anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.datos != widget.datos) _actualizarDatos();
    if (anterior.interactivo != widget.interactivo) {
      // El mapa tarda un momento en tomar su tamaño nuevo al ampliarse.
      _esperaTamano?.cancel();
      _esperaTamano = Timer(const Duration(milliseconds: 350), _moverCamara);
    } else if (anterior.vista != widget.vista) {
      _moverCamaraTrasDibujar(animar: true);
    } else if (widget.vista.sigueAlBus &&
        (anterior.datos.rumboGrados != widget.datos.rumboGrados ||
            anterior.datos.posicionBus.latitud !=
                widget.datos.posicionBus.latitud ||
            anterior.datos.posicionBus.longitud !=
                widget.datos.posicionBus.longitud)) {
      // El bus ya llega animado cuadro a cuadro: la cámara solo lo acompaña.
      _moverCamaraTrasDibujar(animar: false);
    }
  }

  /// La cámara depende del tamaño del mapa, que solo se conoce cuando la
  /// pantalla terminó de dibujarse.
  void _moverCamaraTrasDibujar({required bool animar}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _moverCamara(animar: animar);
    });
  }

  static LatLng _punto(CoordenadaGeo c) => LatLng(c.latitud, c.longitud);

  static Map<String, dynamic> _coleccion(List<Map<String, dynamic>> objetos) =>
      {'type': 'FeatureCollection', 'features': objetos};

  static Map<String, dynamic> _linea(List<CoordenadaGeo> puntos) => _coleccion([
    if (puntos.length >= 2)
      {
        'type': 'Feature',
        'properties': <String, dynamic>{},
        'geometry': {
          'type': 'LineString',
          'coordinates': [
            for (final p in puntos) [p.longitud, p.latitud],
          ],
        },
      },
  ]);

  static Map<String, dynamic> _marca(
    double latitud,
    double longitud,
    Map<String, dynamic> propiedades,
  ) => {
    'type': 'Feature',
    'properties': propiedades,
    'geometry': {
      'type': 'Point',
      'coordinates': [longitud, latitud],
    },
  };

  Map<String, Map<String, dynamic>> _fuentes() {
    final datos = widget.datos;
    return {
      _hecho: _linea(datos.recorrido.hecho),
      _pendiente: _linea(datos.recorrido.pendiente),
      _paradas: _coleccion([
        for (var i = 0; i < datos.paradas.length; i++)
          _marca(datos.paradas[i].latitud, datos.paradas[i].longitud, {
            'nombre': datos.paradas[i].nombre,
            'estado': i == datos.progreso.indiceProxima
                ? 'proxima'
                : datos.progreso.yaPaso(i)
                ? 'pasada'
                : 'normal',
          }),
      ]),
      _bus: _coleccion([
        _marca(datos.posicionBus.latitud, datos.posicionBus.longitud, {
          'rumbo': datos.rumboGrados,
        }),
      ]),
    };
  }

  Future<void> _alCargarEstilo() async {
    final mapa = _mapa;
    if (mapa == null || !mounted) return;
    try {
      await _prepararCapas(mapa);
    } catch (_) {
      // Si el conductor cerró la pantalla a mitad de la carga, no hay falla.
      if (mounted) rethrow;
    }
  }

  Future<void> _prepararCapas(MapLibreMapController mapa) async {
    final imagen = await crearImagenBus();
    if (!mounted) return;
    await mapa.addImage(_imagenBus, imagen);
    for (final fuente in _fuentes().entries) {
      if (!mounted) return;
      await mapa.addGeoJsonSource(fuente.key, fuente.value);
    }
    if (!mounted) return;
    const debajo = EstiloMapaCabina.primeraCapaTextos;
    await mapa.addLineLayer(
      _hecho,
      'linea-hecha',
      _estiloLinea('#5A6D81', 5),
      belowLayerId: debajo,
      enableInteraction: false,
    );
    await mapa.addLineLayer(
      _pendiente,
      'borde-pendiente',
      _estiloLinea('#0B3A44', 10),
      belowLayerId: debajo,
      enableInteraction: false,
    );
    await mapa.addLineLayer(
      _pendiente,
      'linea-pendiente',
      _estiloLinea('#22B8CF', 5.5),
      belowLayerId: debajo,
      enableInteraction: false,
    );
    List<Object> segunEstado(Object proxima, Object pasada, Object normal) => [
      'match',
      ['get', 'estado'],
      'proxima',
      proxima,
      'pasada',
      pasada,
      normal,
    ];
    await mapa.addCircleLayer(
      _paradas,
      'puntos-paradas',
      CircleLayerProperties(
        circleRadius: segunEstado(7, 4.5, 5),
        circleColor: segunEstado('#E0A030', '#2A3644', '#0F141A'),
        circleStrokeColor: segunEstado('#EEF2F6', '#6B7F93', '#EEF2F6'),
        circleStrokeWidth: 2.5,
      ),
      enableInteraction: false,
    );
    await mapa.addSymbolLayer(
      _paradas,
      'nombres-paradas',
      SymbolLayerProperties(
        textField: const ['get', 'nombre'],
        textFont: const [EstiloMapaCabina.fuenteNegrita],
        textSize: 13,
        textAnchor: 'top',
        textOffset: const [0, 1.6],
        textColor: segunEstado('#F5C467', '#93A4B6', '#EEF2F6'),
        textHaloColor: '#0F141A',
        textHaloWidth: 1.8,
        textOptional: true,
      ),
      enableInteraction: false,
    );
    await mapa.addSymbolLayer(
      _bus,
      'icono-del-bus',
      const SymbolLayerProperties(
        iconImage: _imagenBus,
        iconSize: 0.5,
        iconRotate: ['get', 'rumbo'],
        iconRotationAlignment: 'map',
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
      ),
      enableInteraction: false,
    );
    if (!mounted) return;
    _listo = true;
    await _actualizarDatos();
    await _moverCamara(animar: false);
    if (mounted) widget.alCargar();
  }

  static LineLayerProperties _estiloLinea(String color, double ancho) =>
      LineLayerProperties(
        lineColor: color,
        lineWidth: ancho,
        lineCap: 'round',
        lineJoin: 'round',
      );

  /// Envía ruta, paradas y bus al mapa. Si llegan cambios mientras se envían
  /// otros, solo se manda el último para no atrasarse.
  Future<void> _actualizarDatos() async {
    if (!_listo) return;
    if (_enviando) {
      _hayCambios = true;
      return;
    }
    _enviando = true;
    try {
      do {
        _hayCambios = false;
        for (final fuente in _fuentes().entries) {
          if (!mounted) return;
          await _mapa!.setGeoJsonSource(fuente.key, fuente.value);
        }
      } while (_hayCambios && mounted);
    } finally {
      _enviando = false;
    }
  }

  /// Cámara de la vista elegida; `null` si el conductor movió el mapa.
  CamaraCabina? _camara() {
    final tamano = context.size ?? Size.zero;
    final datos = widget.datos;
    return switch (widget.vista) {
      VistaMapaCabina.libre => null,
      VistaMapaCabina.desdeArriba => CamaraCabina.desdeArriba(
        datos.posicionBus,
      ),
      VistaMapaCabina.conduccion => CamaraCabina.conduccion(
        posicionBus: datos.posicionBus,
        rumboGrados: datos.rumboGrados,
        alto: tamano.height,
      ),
      VistaMapaCabina.rutaCompleta => CamaraCabina.rutaCompleta(
        puntos: datos.puntosVisibles,
        tamano: tamano,
        // Ampliado hay espacio para los nombres y los créditos del mapa.
        margen: widget.interactivo
            ? const EdgeInsets.fromLTRB(44, 78, 68, 84)
            : const EdgeInsets.fromLTRB(44, 66, 68, 50),
      ),
    };
  }

  Future<void> _moverCamara({bool animar = true}) async {
    final mapa = _mapa;
    if (!_listo || !mounted || mapa == null) return;
    final camara = _camara();
    if (camara == null) return;
    final destino = CameraUpdate.newCameraPosition(
      CameraPosition(
        target: _punto(camara.centro),
        zoom: camara.zoom,
        tilt: camara.inclinacion,
        bearing: camara.giro,
      ),
    );
    if (animar && !MediaQuery.disableAnimationsOf(context)) {
      await mapa.animateCamera(
        destino,
        duration: const Duration(milliseconds: 700),
      );
    } else {
      await mapa.moveCamera(destino);
    }
  }

  @override
  Widget build(BuildContext context) {
    final zona = widget.datos.zonaRuta;
    return MapLibreMap(
      styleString: EstiloMapaCabina.json,
      initialCameraPosition: CameraPosition(
        target: _punto(widget.datos.posicionBus),
        zoom: 14.6,
      ),
      onMapCreated: (mapa) => _mapa = mapa,
      onStyleLoadedCallback: _alCargarEstilo,
      onCameraMoveStarted: (motivo) {
        if (widget.interactivo && motivo == CameraMoveReason.gesture) {
          widget.alMoverConDedo();
        }
      },
      gestureRecognizers: {
        if (widget.interactivo)
          Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
      minMaxZoomPreference: MinMaxZoomPreference(zona.zoomMinimo, 18),
      cameraTargetBounds: CameraTargetBounds(
        LatLngBounds(
          southwest: LatLng(zona.sur, zona.oeste),
          northeast: LatLng(zona.norte, zona.este),
        ),
      ),
      scrollGesturesEnabled: widget.interactivo,
      zoomGesturesEnabled: widget.interactivo,
      doubleClickZoomEnabled: widget.interactivo,
      dragEnabled: false,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      compassEnabled: false,
      attributionButtonPosition: AttributionButtonPosition.bottomLeft,
    );
  }
}
