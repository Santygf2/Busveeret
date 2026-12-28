import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../configuracion/configuracion_entorno.dart';

/// Error tipado para respuestas del backend FastAPI de Busveeret.
class ExcepcionApi implements Exception {
  const ExcepcionApi({
    required this.mensaje,
    this.codigoEstado,
    this.codigoInterno,
  });

  final String mensaje;
  final int? codigoEstado;
  final String? codigoInterno;

  @override
  String toString() => mensaje;
}

/// Cliente HTTP base preparado para los routers REST en español del backend:
/// `/autenticacion`, `/empresas` y `/superadmin`.
class ClienteApi {
  ClienteApi({
    String? urlBase,
    http.Client? clienteHttp,
    this.obtenerTokenAcceso,
    this.renovarSesion,
  })  : _urlBase = (urlBase ?? ConfiguracionEntorno.urlBaseApi).replaceAll(RegExp(r'/$'), ''),
        _clienteHttp = clienteHttp ?? http.Client();

  final String _urlBase;
  final http.Client _clienteHttp;
  final String? Function()? obtenerTokenAcceso;

  /// Pide tokens nuevos cuando el servidor responde 401. Devuelve `true` si la
  /// solicitud se puede repetir con el token renovado.
  final Future<bool> Function()? renovarSesion;

  static const Duration _tiempoEspera = Duration(seconds: 20);

  Map<String, String> _construirEncabezados({bool incluirAutorizacion = true}) {
    final encabezados = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
    if (incluirAutorizacion) {
      final token = obtenerTokenAcceso?.call();
      if (token != null && token.isNotEmpty) {
        encabezados['Authorization'] = 'Bearer $token';
      }
    }
    return encabezados;
  }

  Future<Map<String, dynamic>> obtener(
    String ruta, {
    bool incluirAutorizacion = true,
  }) async {
    return _ejecutar(
      autorizada: incluirAutorizacion,
      () => _clienteHttp.get(
        Uri.parse('$_urlBase$ruta'),
        headers: _construirEncabezados(incluirAutorizacion: incluirAutorizacion),
      ),
    );
  }

  Future<Map<String, dynamic>> enviarPost(
    String ruta, {
    Map<String, dynamic>? cuerpo,
    bool incluirAutorizacion = true,
  }) async {
    return _ejecutar(
      autorizada: incluirAutorizacion,
      () => _clienteHttp.post(
        Uri.parse('$_urlBase$ruta'),
        headers: _construirEncabezados(incluirAutorizacion: incluirAutorizacion),
        body: cuerpo == null ? null : jsonEncode(cuerpo),
      ),
    );
  }

  Future<Map<String, dynamic>> enviarPatch(
    String ruta, {
    Map<String, dynamic>? cuerpo,
    bool incluirAutorizacion = true,
  }) async {
    return _ejecutar(
      autorizada: incluirAutorizacion,
      () => _clienteHttp.patch(
        Uri.parse('$_urlBase$ruta'),
        headers: _construirEncabezados(incluirAutorizacion: incluirAutorizacion),
        body: cuerpo == null ? null : jsonEncode(cuerpo),
      ),
    );
  }

  Future<Map<String, dynamic>> enviarPut(
    String ruta, {
    Map<String, dynamic>? cuerpo,
    bool incluirAutorizacion = true,
  }) async {
    return _ejecutar(
      autorizada: incluirAutorizacion,
      () => _clienteHttp.put(
        Uri.parse('$_urlBase$ruta'),
        headers: _construirEncabezados(incluirAutorizacion: incluirAutorizacion),
        body: cuerpo == null ? null : jsonEncode(cuerpo),
      ),
    );
  }

  Future<Map<String, dynamic>> enviarDelete(
    String ruta, {
    bool incluirAutorizacion = true,
  }) async {
    return _ejecutar(
      autorizada: incluirAutorizacion,
      () => _clienteHttp.delete(
        Uri.parse('$_urlBase$ruta'),
        headers: _construirEncabezados(incluirAutorizacion: incluirAutorizacion),
      ),
    );
  }

  /// Envía archivos multipart/form-data (ej. certificados de Conductor Particular).
  Future<Map<String, dynamic>> enviarMultipart(
    String ruta, {
    required Map<String, ({String nombreArchivo, List<int> bytes})> archivos,
    Map<String, String>? campos,
    bool incluirAutorizacion = true,
  }) async {
    return _ejecutar(autorizada: incluirAutorizacion, () async {
      final solicitud = http.MultipartRequest('POST', Uri.parse('$_urlBase$ruta'));
      solicitud.headers['Accept'] = 'application/json';
      if (incluirAutorizacion) {
        final token = obtenerTokenAcceso?.call();
        if (token != null && token.isNotEmpty) {
          solicitud.headers['Authorization'] = 'Bearer $token';
        }
      }
      if (campos != null) {
        solicitud.fields.addAll(campos);
      }
      for (final entrada in archivos.entries) {
        solicitud.files.add(
          http.MultipartFile.fromBytes(
            entrada.key,
            entrada.value.bytes,
            filename: entrada.value.nombreArchivo,
          ),
        );
      }
      final respuestaStream = await _clienteHttp.send(solicitud);
      return http.Response.fromStream(respuestaStream);
    });
  }

  Future<Map<String, dynamic>> _ejecutar(
    Future<http.Response> Function() solicitud, {
    required bool autorizada,
  }) async {
    try {
      final tokenUsado = autorizada ? obtenerTokenAcceso?.call() : null;
      var respuesta = await solicitud().timeout(_tiempoEspera);
      if (respuesta.statusCode == 401 &&
          tokenUsado != null &&
          tokenUsado.isNotEmpty &&
          await _hayTokenNuevo(tokenUsado)) {
        respuesta = await solicitud().timeout(_tiempoEspera);
      }
      final cuerpoDecodificado = _decodificarCuerpo(respuesta.body);

      if (respuesta.statusCode >= 200 && respuesta.statusCode < 300) {
        return cuerpoDecodificado;
      }

      throw ExcepcionApi(
        mensaje: _mensajeDeError(cuerpoDecodificado, respuesta.statusCode),
        codigoEstado: respuesta.statusCode,
        codigoInterno: cuerpoDecodificado['codigo']?.toString(),
      );
    } on TimeoutException {
      throw const ExcepcionApi(
        mensaje: 'El servidor tardó demasiado en responder. Verifica tu conexión e inténtalo de nuevo.',
      );
    } on ExcepcionApi {
      rethrow;
    } catch (_) {
      throw const ExcepcionApi(
        mensaje: 'No hubo conexión con el servidor. Revisa tu red e inténtalo de nuevo.',
      );
    }
  }

  /// Otra solicitud pudo renovar la sesión mientras esta viajaba: en ese caso
  /// basta con repetirla.
  Future<bool> _hayTokenNuevo(String tokenUsado) async {
    final actual = obtenerTokenAcceso?.call();
    if (actual == null || actual.isEmpty) return false;
    if (actual != tokenUsado) return true;
    return await renovarSesion?.call() ?? false;
  }

  /// Los servicios de Busveeret explican el motivo en `detalle`. FastAPI usa
  /// `detail`, que en las validaciones (422) es una lista técnica en inglés.
  static String _mensajeDeError(Map<String, dynamic> cuerpo, int codigoEstado) {
    for (final clave in const ['detalle', 'detail', 'mensaje']) {
      final valor = cuerpo[clave];
      if (valor is String && valor.trim().isNotEmpty) return valor;
    }
    if (cuerpo['detail'] is List) {
      return 'Hay un dato que no se pudo aceptar. Revisa los campos.';
    }
    return 'No se pudo completar la solicitud (código $codigoEstado).';
  }

  Map<String, dynamic> _decodificarCuerpo(String cuerpoCrudo) {
    if (cuerpoCrudo.trim().isEmpty) return const <String, dynamic>{};
    try {
      final decodificado = jsonDecode(cuerpoCrudo);
      if (decodificado is Map<String, dynamic>) {
        return decodificado;
      }
      return <String, dynamic>{'datos': decodificado};
    } catch (_) {
      return <String, dynamic>{'mensaje': cuerpoCrudo};
    }
  }

  void cerrar() => _clienteHttp.close();
}
