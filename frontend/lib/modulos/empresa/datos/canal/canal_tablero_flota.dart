import 'dart:async';
import 'dart:convert';

import '../../dominio/eventos_flota.dart';
import 'conexion_canal.dart';

typedef ConectorCanal = Future<Stream<String>> Function(Uri direccion);

/// Canal en vivo de la flota (`/flota/tablero/ws`).
///
/// Se reconecta solo, esperando cada vez un poco más, y avisa cuándo está
/// abierto para que el panel sepa si debe seguir consultando el tablero.
class CanalTableroFlota {
  CanalTableroFlota({
    required this.urlBase,
    required this.obtenerToken,
    this.conectar = conectarCanal,
    this.esperaInicial = const Duration(seconds: 2),
    this.esperaMaxima = const Duration(minutes: 1),
  });

  final String urlBase;
  final String? Function() obtenerToken;
  final ConectorCanal conectar;
  final Duration esperaInicial;
  final Duration esperaMaxima;

  /// Dirección del canal; `http` pasa a `ws` y `https` a `wss`.
  static Uri direccion(String urlBase, String token) {
    final base = Uri.parse(urlBase);
    final ruta = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '$ruta/flota/tablero/ws',
      queryParameters: {'token': token},
    );
  }

  Stream<EventoFlota> escuchar() {
    late final StreamController<EventoFlota> salida;
    StreamSubscription<String>? suscripcion;
    Timer? reintento;
    var espera = esperaInicial;
    var activo = true;

    late final Future<void> Function() abrir;

    void programarReintento() {
      if (!activo) return;
      reintento = Timer(espera, abrir);
      espera = espera * 2 > esperaMaxima ? esperaMaxima : espera * 2;
    }

    abrir = () async {
      final token = obtenerToken();
      if (token == null || token.isEmpty) {
        programarReintento();
        return;
      }
      final Stream<String> mensajes;
      try {
        mensajes = await conectar(direccion(urlBase, token));
      } catch (_) {
        programarReintento();
        return;
      }
      if (!activo) {
        // El panel se cerró mientras se abría el canal: escuchar y cancelar
        // es lo que cierra la conexión.
        await mensajes.listen(null).cancel();
        return;
      }
      espera = esperaInicial;
      salida.add(const CanalAbierto());
      suscripcion = mensajes.listen(
        (texto) {
          final evento = _interpretar(texto);
          if (evento != null) salida.add(evento);
        },
        onError: (_) {},
        onDone: () {
          if (!activo) return;
          salida.add(const CanalCerrado());
          programarReintento();
        },
      );
    };

    salida = StreamController<EventoFlota>(
      onListen: abrir,
      onCancel: () async {
        activo = false;
        reintento?.cancel();
        await suscripcion?.cancel();
      },
    );
    return salida.stream;
  }

  static EventoFlota? _interpretar(String texto) {
    try {
      final json = jsonDecode(texto);
      return json is Map<String, dynamic> ? EventoFlota.desdeJson(json) : null;
    } on FormatException {
      return null;
    }
  }
}
