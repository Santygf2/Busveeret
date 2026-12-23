/// Abre un enlace fuera de la app sin agregar dependencias.
///
/// Hoy solo es posible en web. En celular haría falta `url_launcher` en el
/// `pubspec.yaml` compartido, así que ahí responde `false` y quien llama debe
/// ofrecer copiar el enlace.
library;

export 'abrir_enlace_io.dart'
    if (dart.library.js_interop) 'abrir_enlace_web.dart';
