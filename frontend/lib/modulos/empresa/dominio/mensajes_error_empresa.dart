import '../../../nucleo/red/cliente_api.dart';

/// Explica los errores del backend en palabras claras.
///
/// El backend envía el motivo en `detalle` y `ClienteApi` (compartido) lee
/// `detail`, así que llega un texto genérico ("código 409"). Si el mensaje ya
/// viene explicado se respeta: al corregirse el cliente, esto deja de actuar.
extension MensajeClaroEmpresa on ExcepcionApi {
  static const Map<String, String> _porCodigo = {
    'NIT_DUPLICADO': 'Ese NIT ya está registrado en Busveeret.',
    'EMPRESA_DUPLICADA': 'Ya existe una empresa con esos datos.',
    'CORREO_DUPLICADO': 'Ese correo ya tiene una cuenta.',
    'CONTRASENA_DEBIL': 'La contraseña es muy débil. Usa una más segura.',
    'CREDENCIALES_INVALIDAS': 'El correo o la contraseña no son correctos.',
    'CUENTA_INACTIVA': 'Esta cuenta está deshabilitada.',
    'OTP_REENVIO_LIMITADO':
        'Ya te enviamos un código. Espera 30 segundos para pedir otro.',
    'OTP_REQUERIDO_EMPRESA': 'Escribe el código que llegó a tu correo.',
    'OTP_INVALIDO': 'El código no es correcto o ya venció. Pide uno nuevo.',
    'OTP_ENVIO_FALLIDO':
        'No pudimos enviar el código a tu correo. Inténtalo de nuevo.',
    'OTP_SMTP_NO_CONFIGURADO':
        'El envío de códigos no está disponible por ahora.',
    'EMPRESA_SUSPENDIDA':
        'Tu empresa está suspendida. Comunícate con Busveeret.',
    'EMPRESA_NO_ENCONTRADA': 'No encontramos los datos de tu empresa.',
    'WOMPI_DESHABILITADO': 'Los pagos no están disponibles por ahora.',
    'WOMPI_NO_DISPONIBLE':
        'Wompi no responde en este momento. Inténtalo en unos minutos.',
    'CONDUCTOR_BUS_DUPLICADO': 'Ya registraste un conductor con esa cédula.',
    'CONDUCTOR_NO_ENCONTRADO':
        'Ese conductor ya no existe. Actualiza la lista.',
    'RUTA_NO_ENCONTRADA': 'Esa ruta ya no existe. Actualiza la lista.',
    'GEOMETRIA_INVALIDA': 'El recorrido dibujado no es válido.',
    'GEOMETRIA_INSUFICIENTE': 'Dibuja al menos dos puntos del recorrido.',
    'HORA_INVALIDA': 'Revisa las horas de los turnos.',
    'DIA_SEMANA_INVALIDO': 'Revisa los días de los turnos.',
    'TOKEN_EXPIRADO': _sesionVencida,
    'TOKEN_REVOCADO': _sesionVencida,
    'TOKEN_INVALIDO': _sesionVencida,
  };

  static const _sesionVencida = 'Tu sesión venció. Vuelve a entrar.';

  String get mensajeClaro {
    final generico = mensaje.startsWith('No se pudo completar la solicitud (');
    // Las validaciones de FastAPI (422) llegan como una lista técnica.
    final tecnico = codigoEstado == 422 && mensaje.startsWith('[');
    if (!generico && !tecnico) return mensaje;
    final conocido = _porCodigo[codigoInterno];
    if (conocido != null) return conocido;
    return switch (codigoEstado) {
      400 || 422 => 'Hay un dato que no se pudo aceptar. Revisa los campos.',
      401 => _sesionVencida,
      403 => 'Tu cuenta no tiene permiso para hacer esto.',
      final int estado when estado >= 500 =>
        'El servidor tuvo un problema. Inténtalo en unos minutos.',
      _ => mensaje,
    };
  }
}
