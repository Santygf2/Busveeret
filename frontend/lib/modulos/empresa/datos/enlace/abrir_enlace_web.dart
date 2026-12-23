import 'dart:js_interop';

@JS('window.open')
external JSAny? _abrirVentana(String url, String destino, String opciones);

bool abrirEnlace(String url) {
  _abrirVentana(url, '_blank', 'noopener');
  return true;
}
