import '../almacenamiento/almacen_sesion.dart';
import 'cliente_api.dart';

/// Renueva los tokens con `/autenticacion/refrescar`.
///
/// Es uno solo para los cuatro servicios: si varias solicitudes reciben 401 a
/// la vez, todas esperan la misma renovación.
class RenovadorSesion {
  RenovadorSesion({
    required this.almacen,
    required this.clienteApi,
    required this.alVencer,
  });

  final AlmacenSesion almacen;

  /// Cliente de `autenticacion_core` sin renovación propia, para no llamarse a
  /// sí mismo.
  final ClienteApi clienteApi;

  /// Se llama cuando el servidor ya no acepta el token de refresco.
  final void Function() alVencer;

  Future<bool>? _enCurso;

  Future<bool> renovar() =>
      _enCurso ??= _renovar().whenComplete(() => _enCurso = null);

  Future<bool> _renovar() async {
    final refresco = almacen.tokenRefresco;
    if (refresco == null || refresco.isEmpty) return false;

    final Map<String, dynamic> respuesta;
    try {
      respuesta = await clienteApi.enviarPost(
        '/autenticacion/refrescar',
        cuerpo: {'token_refresco': refresco},
        incluirAutorizacion: false,
      );
    } on ExcepcionApi catch (error) {
      // Sin red o con el servidor caído la sesión se conserva.
      if (error.codigoEstado != 401) rethrow;
      if (almacen.tokenRefresco == refresco) alVencer();
      return false;
    }

    // Si se cerró la sesión mientras tanto, no se revive.
    if (almacen.tokenRefresco != refresco) return false;
    final acceso = respuesta['token_acceso']?.toString() ?? '';
    if (acceso.isEmpty) return false;
    await almacen.guardarTokens(
      tokenAcceso: acceso,
      tokenRefresco: respuesta['token_refresco']?.toString() ?? refresco,
    );
    return true;
  }
}
