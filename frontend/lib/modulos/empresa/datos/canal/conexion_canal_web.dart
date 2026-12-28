import 'dart:async';
import 'dart:js_interop';

@JS('WebSocket')
extension type _WebSocketNavegador._(JSObject _) implements JSObject {
  external _WebSocketNavegador(String url);

  external set onopen(JSFunction? manejador);
  external set onmessage(JSFunction? manejador);
  external set onclose(JSFunction? manejador);
  external void close();
}

extension type _EventoMensaje._(JSObject _) implements JSObject {
  external JSAny? get data;
}

/// Completa cuando el canal queda abierto y falla si no se pudo abrir.
/// El flujo termina al cerrarse el canal; cancelar la suscripción lo cierra.
Future<Stream<String>> conectarCanal(Uri direccion) {
  final apertura = Completer<Stream<String>>();
  final canal = _WebSocketNavegador(direccion.toString());
  final mensajes = StreamController<String>(onCancel: () => canal.close());

  canal.onopen = ((JSAny? _) {
    if (!apertura.isCompleted) apertura.complete(mensajes.stream);
  }).toJS;
  canal.onmessage = ((_EventoMensaje evento) {
    final datos = evento.data;
    if (datos.isA<JSString>() && !mensajes.isClosed) {
      mensajes.add((datos as JSString).toDart);
    }
  }).toJS;
  // El navegador siempre emite `close`, también cuando falla la apertura.
  canal.onclose = ((JSAny? _) {
    if (!apertura.isCompleted) {
      apertura.completeError(StateError('No se pudo abrir el canal en vivo.'));
    }
    mensajes.close();
  }).toJS;

  return apertura.future;
}
