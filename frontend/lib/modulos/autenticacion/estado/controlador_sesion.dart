import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../nucleo/proveedores_nucleo.dart';
import '../datos/repositorio_autenticacion.dart';
import '../modelos/modelos_autenticacion.dart';

/// Proveedor del repositorio de autenticación (HTTP real o simulado según entorno).
final proveedorRepositorioAutenticacion = Provider<RepositorioAutenticacion>((ref) {
  if (ConfiguracionEntorno.usarModoSimulado) {
    return RepositorioAutenticacionSimulado();
  }
  final clienteApi = ref.watch(proveedorClienteApi);
  return RepositorioAutenticacionHttp(clienteApi: clienteApi);
});

/// Controlador central de la sesión autenticada en Busveeret.
class ControladorSesion extends Notifier<SesionActiva?> {
  @override
  SesionActiva? build() => null;

  Future<RespuestaSolicitudOtp> solicitarOtp({required String correo}) {
    return ref.read(proveedorRepositorioAutenticacion).solicitarOtp(correo: correo);
  }

  Future<SesionActiva> registrarUsuario({
    required String correo,
    required String contrasena,
    required String nombreCompleto,
    required String codigoOtp,
  }) async {
    final sesion = await ref.read(proveedorRepositorioAutenticacion).registrarUsuario(
          correo: correo,
          contrasena: contrasena,
          nombreCompleto: nombreCompleto,
          codigoOtp: codigoOtp,
        );
    await _persistirSesion(sesion);
    return sesion;
  }

  Future<SesionActiva> iniciarSesionCorreo({
    required String correo,
    required String contrasena,
    String? codigoOtp,
  }) async {
    final sesion = await ref.read(proveedorRepositorioAutenticacion).iniciarSesionCorreo(
          correo: correo,
          contrasena: contrasena,
          codigoOtp: codigoOtp,
        );
    await _persistirSesion(sesion);
    return sesion;
  }

  Future<SesionActiva> iniciarSesionOAuth({
    required ProveedorOAuth proveedor,
    required String tokenId,
  }) async {
    final sesion = await ref.read(proveedorRepositorioAutenticacion).iniciarSesionOAuth(
          proveedor: proveedor,
          tokenId: tokenId,
        );
    await _persistirSesion(sesion);
    return sesion;
  }

  Future<SesionActiva> iniciarSesionConductorBus({
    required String cedula,
    required String codigoEmpresa,
  }) async {
    final sesion = await ref.read(proveedorRepositorioAutenticacion).iniciarSesionConductorBus(
          cedula: cedula,
          codigoEmpresa: codigoEmpresa,
        );
    await _persistirSesion(sesion);
    return sesion;
  }

  Future<SesionActiva> registrarEmpresa({
    required String razonSocial,
    required String nit,
    required String correoCorporativo,
    required String contrasena,
    required String telefono,
    required String direccion,
  }) async {
    final sesion = await ref.read(proveedorRepositorioAutenticacion).registrarEmpresa(
          razonSocial: razonSocial,
          nit: nit,
          correoCorporativo: correoCorporativo,
          contrasena: contrasena,
          telefono: telefono,
          direccion: direccion,
        );
    await _persistirSesion(sesion);
    return sesion;
  }

  Future<SesionActiva> alternarPerfil(RolUsuario rolDestino) async {
    final sesionActual = state;
    if (sesionActual == null) {
      throw StateError('No hay una sesión activa para alternar perfil.');
    }
    final sesionActualizada = await ref
        .read(proveedorRepositorioAutenticacion)
        .alternarPerfil(
          sesionActual: sesionActual,
          rolDestino: rolDestino,
        );
    await _persistirSesion(sesionActualizada);
    return sesionActualizada;
  }

  Future<SolicitudAprobacion> enviarSolicitudConductorParticular(
    Map<TipoCertificadoParticular, ArchivoCertificadoLocal> archivos,
  ) async {
    final sesionActual = state;
    if (sesionActual == null || sesionActual.usuario == null) {
      throw StateError('No hay una sesión de usuario activa para subir certificados.');
    }
    final solicitud = await ref
        .read(proveedorRepositorioAutenticacion)
        .enviarSolicitudConductorParticular(
          sesionActual: sesionActual,
          archivos: archivos,
        );
    final usuarioActualizado = sesionActual.usuario!.copiarCon(
      estadoConductorParticular: EstadoConductorParticular.pendiente,
    );
    state = sesionActual.copiarCon(
      usuario: usuarioActualizado,
      solicitudParticular: solicitud,
    );
    return solicitud;
  }

  void actualizarEmpresa(EmpresaResumen empresa) {
    final actual = state;
    if (actual == null) return;
    state = actual.copiarCon(empresa: empresa);
  }

  Future<void> cerrarSesion() async {
    await ref.read(proveedorRepositorioAutenticacion).cerrarSesion();
    await ref.read(proveedorAlmacenSesion).limpiar();
    state = null;
  }

  Future<void> _persistirSesion(SesionActiva sesion) async {
    await ref.read(proveedorAlmacenSesion).guardarTokens(
          tokenAcceso: sesion.tokens.tokenAcceso,
          tokenRefresco: sesion.tokens.tokenRefresco,
        );
    state = sesion;
  }
}

/// Proveedor reactivo de la sesión activa (`null` cuando no hay usuario autenticado).
final proveedorSesion = NotifierProvider<ControladorSesion, SesionActiva?>(
  ControladorSesion.new,
);
