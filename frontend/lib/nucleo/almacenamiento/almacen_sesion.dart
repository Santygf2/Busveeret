import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Contrato de almacenamiento de credenciales de sesión JWT.
abstract class AlmacenSesion {
  String? get tokenAcceso;
  String? get tokenRefresco;

  /// Perfil de la sesión en JSON, para reabrir la app sin volver a entrar.
  String? get datosSesion;

  Future<void> guardarTokens({
    required String tokenAcceso,
    required String tokenRefresco,
  });

  Future<void> guardarDatosSesion(String datos);

  Future<void> limpiar();
}

/// Implementación en memoria desacoplada para desarrollo y pruebas automatizadas.
class AlmacenSesionMemoria implements AlmacenSesion {
  String? _tokenAcceso;
  String? _tokenRefresco;
  String? _datosSesion;

  @override
  String? get tokenAcceso => _tokenAcceso;

  @override
  String? get tokenRefresco => _tokenRefresco;

  @override
  String? get datosSesion => _datosSesion;

  @override
  Future<void> guardarTokens({
    required String tokenAcceso,
    required String tokenRefresco,
  }) async {
    _tokenAcceso = tokenAcceso;
    _tokenRefresco = tokenRefresco;
  }

  @override
  Future<void> guardarDatosSesion(String datos) async => _datosSesion = datos;

  @override
  Future<void> limpiar() async {
    _tokenAcceso = null;
    _tokenRefresco = null;
    _datosSesion = null;
  }
}

/// Guarda la sesión cifrada en el dispositivo (Keystore en Android, Llavero en
/// iOS) y mantiene una copia en memoria para leerla sin esperar.
///
/// Si el almacén del dispositivo falla, la sesión sigue funcionando en memoria
/// hasta cerrar la app.
class AlmacenSesionSegura extends AlmacenSesionMemoria {
  AlmacenSesionSegura({FlutterSecureStorage? almacen})
      : _almacen = almacen ?? const FlutterSecureStorage();

  static const String clave = 'busveeret_sesion';

  final FlutterSecureStorage _almacen;
  Future<void> _cola = Future.value();

  /// Lee la sesión guardada. Debe llamarse una vez, antes de abrir la app.
  Future<void> cargar() async {
    try {
      final crudo = await _almacen.read(key: clave);
      if (crudo == null) return;
      final json = jsonDecode(crudo) as Map<String, dynamic>;
      _tokenAcceso = json['token_acceso'] as String?;
      _tokenRefresco = json['token_refresco'] as String?;
      _datosSesion = json['sesion'] as String?;
    } catch (error) {
      debugPrint('No se pudo leer la sesión guardada: ${error.runtimeType}');
      await limpiar();
    }
  }

  @override
  Future<void> guardarTokens({
    required String tokenAcceso,
    required String tokenRefresco,
  }) async {
    await super.guardarTokens(
      tokenAcceso: tokenAcceso,
      tokenRefresco: tokenRefresco,
    );
    await _escribir();
  }

  @override
  Future<void> guardarDatosSesion(String datos) async {
    await super.guardarDatosSesion(datos);
    await _escribir();
  }

  @override
  Future<void> limpiar() async {
    await super.limpiar();
    await _encolar(() => _almacen.delete(key: clave));
  }

  Future<void> _escribir() {
    final contenido = jsonEncode({
      'token_acceso': _tokenAcceso,
      'token_refresco': _tokenRefresco,
      'sesion': _datosSesion,
    });
    return _encolar(() => _almacen.write(key: clave, value: contenido));
  }

  /// Las escrituras van en orden: cerrar sesión nunca queda pisado por un
  /// guardado anterior.
  Future<void> _encolar(Future<void> Function() accion) {
    return _cola = _cola.then((_) => accion()).catchError((Object error) {
      debugPrint('No se pudo guardar la sesión: ${error.runtimeType}');
    });
  }
}
