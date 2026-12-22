/// Umbrales oficiales de alertas de voz pregrabada (OpenSpec 02 + referencia `RouteCompanionConfig`).
enum UmbralAlertaVoz {
  cincoMinutos(
    5,
    'assets/audio/5_min.mp3',
    'Bus pasa en 5 minutos',
  ),
  tresMinutos(
    3,
    'assets/audio/3_min.mp3',
    'Bus pasa en 3 minutos',
  ),
  unMinuto(
    1,
    'assets/audio/1_min.mp3',
    'El bus llegará en menos de un minuto',
  );

  const UmbralAlertaVoz(this.minutos, this.rutaAsset, this.mensajeVoz);

  final int minutos;
  final String rutaAsset;
  final String mensajeVoz;
}

/// Evento emitido cuando un bus cruza un umbral de llegada por primera vez.
class EventoAlertaVoz {
  const EventoAlertaVoz({
    required this.viajeId,
    required this.nombreRuta,
    required this.umbral,
    required this.emitidoEn,
  });

  final String viajeId;
  final String nombreRuta;
  final UmbralAlertaVoz umbral;
  final DateTime emitidoEn;
}

/// Puerto desacoplado de reproducción de audio pregrabado (permite pruebas sin hardware de audio).
abstract class PuertoReproductorAudioVoz {
  Future<void> reproducir(EventoAlertaVoz evento);
}

/// Reproductor silencioso/registrador por defecto para entorno multiplataforma y pruebas.
class ReproductorAudioVozRegistro implements PuertoReproductorAudioVoz {
  final List<EventoAlertaVoz> historial = [];

  @override
  Future<void> reproducir(EventoAlertaVoz evento) async {
    historial.add(evento);
  }
}

/// Motor de evaluación de umbrales de voz pregrabada (5, 3 y <1 min) con
/// deduplicación estricta por `viajeId` y umbral.
class MotorAlertasVozBus {
  MotorAlertasVozBus({PuertoReproductorAudioVoz? reproductor})
      : _reproductor = reproductor ?? ReproductorAudioVozRegistro();

  final PuertoReproductorAudioVoz _reproductor;
  final Map<String, Set<UmbralAlertaVoz>> _emitidosPorViaje = {};
  bool habilitado = true;

  /// Evalúa el ETA en minutos de un bus y dispara la alerta de voz solo si
  /// corresponde a un umbral (5, 3 o <=1 min) que no se haya reproducido antes
  /// para ese mismo `viajeId`.
  Future<EventoAlertaVoz?> evaluarEta({
    required String viajeId,
    required String nombreRuta,
    required double etaMinutos,
  }) async {
    if (!habilitado || etaMinutos < 0) return null;

    final umbral = calcularUmbral(etaMinutos);
    if (umbral == null) return null;

    final emitidos = _emitidosPorViaje.putIfAbsent(viajeId, () => {});
    if (emitidos.contains(umbral)) {
      return null;
    }

    emitidos.add(umbral);
    final evento = EventoAlertaVoz(
      viajeId: viajeId,
      nombreRuta: nombreRuta,
      umbral: umbral,
      emitidoEn: DateTime.now(),
    );
    await _reproductor.reproducir(evento);
    return evento;
  }

  /// Mapea un ETA en minutos al umbral correspondiente (5, 3 o <=1 min).
  static UmbralAlertaVoz? calcularUmbral(double etaMinutos) {
    if (etaMinutos <= 1.0) return UmbralAlertaVoz.unMinuto;
    if (etaMinutos <= 3.0) return UmbralAlertaVoz.tresMinutos;
    if (etaMinutos <= 5.0) return UmbralAlertaVoz.cincoMinutos;
    return null;
  }

  void limpiarHistorialViaje(String viajeId) {
    _emitidosPorViaje.remove(viajeId);
  }
}
