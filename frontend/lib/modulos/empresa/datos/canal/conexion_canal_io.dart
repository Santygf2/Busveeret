import 'dart:io';

/// Completa cuando el canal queda abierto y falla si no se pudo abrir.
/// El flujo termina al cerrarse el canal; cancelar la suscripción lo cierra.
Future<Stream<String>> conectarCanal(Uri direccion) async {
  final canal = await WebSocket.connect(direccion.toString());
  // Sin latidos, un celular que pierde la red no se entera del corte.
  canal.pingInterval = const Duration(seconds: 20);
  return canal.where((m) => m is String).cast<String>();
}
