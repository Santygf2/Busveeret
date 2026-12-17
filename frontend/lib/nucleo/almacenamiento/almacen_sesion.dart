/// Contrato de almacenamiento de credenciales de sesión JWT.
abstract class AlmacenSesion {
  String? get tokenAcceso;
  String? get tokenRefresco;

  Future<void> guardarTokens({
    required String tokenAcceso,
    required String tokenRefresco,
  });

  Future<void> limpiar();
}

/// Implementación en memoria desacoplada para desarrollo y pruebas automatizadas.
class AlmacenSesionMemoria implements AlmacenSesion {
  String? _tokenAcceso;
  String? _tokenRefresco;

  @override
  String? get tokenAcceso => _tokenAcceso;

  @override
  String? get tokenRefresco => _tokenRefresco;

  @override
  Future<void> guardarTokens({
    required String tokenAcceso,
    required String tokenRefresco,
  }) async {
    _tokenAcceso = tokenAcceso;
    _tokenRefresco = tokenRefresco;
  }

  @override
  Future<void> limpiar() async {
    _tokenAcceso = null;
    _tokenRefresco = null;
  }
}
