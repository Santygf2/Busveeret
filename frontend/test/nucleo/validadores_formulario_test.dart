import 'package:busveeret_app/nucleo/validadores/validadores_formulario.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ValidadoresFormulario (reglas de referencia y OpenSpec 01)', () {
    test('normaliza y valida correos electrónicos', () {
      expect(ValidadoresFormulario.normalizarCorreo('  ANA@Empresa.CO '), 'ana@empresa.co');
      expect(ValidadoresFormulario.validarCorreo(''), isNotNull);
      expect(ValidadoresFormulario.validarCorreo('correo-invalido'), isNotNull);
      expect(ValidadoresFormulario.validarCorreo('pasajero@busveeret.co'), isNull);
    });

    test('valida contraseñas seguras y confirmación', () {
      expect(ValidadoresFormulario.validarContrasenaSegura('abc123'), isNotNull);
      expect(ValidadoresFormulario.validarContrasenaSegura('solominusculas1'), isNotNull);
      expect(ValidadoresFormulario.validarContrasenaSegura('Busveeret2026'), isNull);
      expect(
        ValidadoresFormulario.validarConfirmacionContrasena('OtraClave1', 'Busveeret2026'),
        isNotNull,
      );
      expect(
        ValidadoresFormulario.validarConfirmacionContrasena('Busveeret2026', 'Busveeret2026'),
        isNull,
      );
    });

    test('valida código OTP de exactamente 6 dígitos', () {
      expect(ValidadoresFormulario.validarCodigoOtp('12345'), isNotNull);
      expect(ValidadoresFormulario.validarCodigoOtp('1234567'), isNotNull);
      expect(ValidadoresFormulario.validarCodigoOtp('482910'), isNull);
    });

    test('valida cédula y código único de empresa para Conductor de Bus', () {
      expect(ValidadoresFormulario.validarCedula('12345'), isNotNull);
      expect(ValidadoresFormulario.validarCedula('1023456789'), isNull);
      expect(ValidadoresFormulario.validarCodigoEmpresa('AB'), isNotNull);
      expect(ValidadoresFormulario.normalizarCodigoEmpresa(' bvr-4821 '), 'BVR-4821');
      expect(ValidadoresFormulario.validarCodigoEmpresa('bvr-4821'), isNull);
    });

    test('valida NIT, teléfono y motivo obligatorio de SuperAdmin', () {
      expect(ValidadoresFormulario.validarNit('12345'), isNotNull);
      expect(ValidadoresFormulario.validarNit('901234567-8'), isNull);
      expect(ValidadoresFormulario.validarNit('901234567'), isNull);
      expect(ValidadoresFormulario.validarTelefono('300123'), isNotNull);
      expect(ValidadoresFormulario.validarTelefono('+57 300 123 4567'), isNull);
      expect(ValidadoresFormulario.validarMotivoObligatorio('Corto'), isNotNull);
      expect(
        ValidadoresFormulario.validarMotivoObligatorio('SOAT vencido en la foto cargada.'),
        isNull,
      );
    });

    test('formatea montos en pesos colombianos (COP)', () {
      expect(ValidadoresFormulario.formatearCop(189000), r'$189.000 COP');
      expect(ValidadoresFormulario.formatearCop(1250000), r'$1.250.000 COP');
    });
  });
}
