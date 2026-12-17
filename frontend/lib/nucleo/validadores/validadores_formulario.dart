/// Validadores y sanitizadores reutilizables extraídos de las apps de referencia
/// (`BusVeeret` Android y `BusVeeret-iOS`) y extendidos con las reglas de
/// `01-arquitectura-core-y-auth`.
///
/// Todos los mensajes explican qué faltó y cómo corregirlo en voz activa.
abstract final class ValidadoresFormulario {
  static final RegExp _patronCorreo = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );
  static final RegExp _patronMayuscula = RegExp(r'[A-Z]');
  static final RegExp _patronMinuscula = RegExp(r'[a-z]');
  static final RegExp _patronDigito = RegExp(r'[0-9]');
  static final RegExp _patronNit = RegExp(r'^\d{8,10}(-\d)?$');
  static final RegExp _patronCodigoEmpresa = RegExp(r'^[A-Z0-9-]{4,16}$');

  /// Normaliza correos igual que `LoginView.swift` (recortado y en minúsculas).
  static String normalizarCorreo(String valor) => valor.trim().toLowerCase();

  /// Extrae únicamente dígitos, útil para cédula, teléfono y OTP.
  static String soloDigitos(String valor) => valor.replaceAll(RegExp(r'[^0-9]'), '');

  /// Normaliza el código único de empresa a mayúsculas sin espacios.
  static String normalizarCodigoEmpresa(String valor) =>
      valor.trim().toUpperCase().replaceAll(' ', '');

  /// Sanitiza teléfono conservando un `+` inicial opcional (referencia Android `LoginViewModel`).
  static String sanitizarTelefono(String valor) {
    final limpio = valor.trim();
    if (limpio.isEmpty) return '';
    final tieneMas = limpio.startsWith('+');
    final digitos = soloDigitos(limpio);
    final acotado = digitos.length > 15 ? digitos.substring(0, 15) : digitos;
    return tieneMas ? '+$acotado' : acotado;
  }

  /// Valida formato de correo electrónico (personal o corporativo).
  static String? validarCorreo(String? valor) {
    final limpio = normalizarCorreo(valor ?? '');
    if (limpio.isEmpty) {
      return 'Ingresa tu correo electrónico.';
    }
    if (!_patronCorreo.hasMatch(limpio)) {
      return 'Revisa el formato del correo, por ejemplo nombre@dominio.com.';
    }
    return null;
  }

  /// Valida contraseña segura para registro (mínimo 8 caracteres, mayúscula, minúscula y número).
  static String? validarContrasenaSegura(String? valor) {
    final texto = valor ?? '';
    if (texto.isEmpty) {
      return 'Crea una contraseña para tu cuenta.';
    }
    if (texto.length < 8) {
      return 'Usa al menos 8 caracteres.';
    }
    if (!_patronMayuscula.hasMatch(texto) ||
        !_patronMinuscula.hasMatch(texto) ||
        !_patronDigito.hasMatch(texto)) {
      return 'Incluye al menos una mayúscula, una minúscula y un número.';
    }
    return null;
  }

  /// Valida contraseña en inicio de sesión (no vacía y mínimo 6 caracteres, paridad con iOS).
  static String? validarContrasenaAcceso(String? valor) {
    final texto = valor ?? '';
    if (texto.isEmpty) {
      return 'Ingresa tu contraseña.';
    }
    if (texto.length < 6) {
      return 'La contraseña debe tener al menos 6 caracteres.';
    }
    return null;
  }

  /// Valida confirmación de contraseña (referencia iOS `RegisterView.swift`).
  static String? validarConfirmacionContrasena(String? valor, String original) {
    if ((valor ?? '').isEmpty) {
      return 'Vuelve a escribir la contraseña.';
    }
    if (valor != original) {
      return 'Las contraseñas no coinciden.';
    }
    return null;
  }

  /// Valida código OTP de 6 dígitos (referencia Android `LoginViewModel.kt`).
  static String? validarCodigoOtp(String? valor) {
    final digitos = soloDigitos(valor ?? '');
    if (digitos.isEmpty) {
      return 'Ingresa el código de 6 dígitos que enviamos.';
    }
    if (digitos.length != 6) {
      return 'El código debe tener exactamente 6 dígitos.';
    }
    return null;
  }

  /// Valida teléfono colombiano o internacional (referencia Android `PhoneCountryUtil.kt`).
  static String? validarTelefono(String? valor) {
    final limpio = sanitizarTelefono(valor ?? '');
    final digitos = soloDigitos(limpio);
    if (digitos.isEmpty) {
      return 'Ingresa un número de teléfono de contacto.';
    }
    if (digitos.length < 10) {
      return 'El número está incompleto. Ejemplo: +57 3001234567.';
    }
    return null;
  }

  /// Valida número de cédula para acceso de Conductor de Bus.
  static String? validarCedula(String? valor) {
    final digitos = soloDigitos(valor ?? '');
    if (digitos.isEmpty) {
      return 'Ingresa tu número de cédula.';
    }
    if (digitos.length < 6 || digitos.length > 10) {
      return 'La cédula debe tener entre 6 y 10 dígitos.';
    }
    return null;
  }

  /// Valida código único corporativo generado por la empresa de transporte.
  static String? validarCodigoEmpresa(String? valor) {
    final limpio = normalizarCodigoEmpresa(valor ?? '');
    if (limpio.isEmpty) {
      return 'Ingresa el código único que te entregó tu empresa.';
    }
    if (!_patronCodigoEmpresa.hasMatch(limpio)) {
      return 'Usa entre 4 y 16 letras o números (ejemplo: BVR-4821).';
    }
    return null;
  }

  /// Valida NIT colombiano para registro de empresa de bus.
  static String? validarNit(String? valor) {
    final limpio = (valor ?? '').trim().replaceAll('.', '').replaceAll(' ', '');
    if (limpio.isEmpty) {
      return 'Ingresa el NIT de la empresa.';
    }
    if (!_patronNit.hasMatch(limpio)) {
      return 'Ingresa un NIT válido (8 a 10 dígitos, dígito verificador opcional, ej. 901234567-8).';
    }
    return null;
  }

  /// Valida campos de texto obligatorios (nombre, razón social, dirección).
  static String? validarTextoRequerido(
    String? valor, {
    required String etiqueta,
    int minimo = 2,
  }) {
    final limpio = (valor ?? '').trim();
    if (limpio.isEmpty) {
      return 'Ingresa $etiqueta.';
    }
    if (limpio.length < minimo) {
      return 'Escribe al menos $minimo caracteres para $etiqueta.';
    }
    return null;
  }

  /// Valida motivo obligatorio para rechazar conductor o suspender empresa en SuperAdmin.
  static String? validarMotivoObligatorio(String? valor, {int minimo = 10}) {
    final limpio = (valor ?? '').trim();
    if (limpio.isEmpty) {
      return 'Describe el motivo para continuar.';
    }
    if (limpio.length < minimo) {
      return 'Agrega un poco más de detalle (mínimo $minimo caracteres).';
    }
    return null;
  }

  /// Formatea montos en pesos colombianos (COP) con separador de miles por punto.
  static String formatearCop(int monto) {
    final texto = monto.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < texto.length; i++) {
      final posicionDesdeFinal = texto.length - i;
      buffer.write(texto[i]);
      if (posicionDesdeFinal > 1 && posicionDesdeFinal % 3 == 1) {
        buffer.write('.');
      }
    }
    final signo = monto < 0 ? '-' : '';
    return '$signo\$${buffer.toString()} COP';
  }
}
