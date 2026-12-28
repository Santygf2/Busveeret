/// Abre un WebSocket con lo que trae el SDK de Dart, sin dependencias nuevas:
/// `dart:io` en celular y escritorio, la API del navegador en web.
library;

export 'conexion_canal_io.dart'
    if (dart.library.js_interop) 'conexion_canal_web.dart';
