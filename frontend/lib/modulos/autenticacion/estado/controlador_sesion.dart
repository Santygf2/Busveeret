import 'dart:async';
import 'dart:convert';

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
  bool _cerrando = false;

  @override
  SesionActiva? build() => _sesionGuardada();

  /// Recupera la sesión que quedó en el dispositivo la última vez.
  SesionActiva? _sesionGuardada() {
    final almacen = ref.read(proveedorAlmacenSesion);
    final datos = almacen.datosSesion;
    final acceso = almacen.tokenAcceso;
    final refresco = almacen.tokenRefresco;
    if (datos == null || acceso == null || refresco == null) return null;
    try {
      return SesionActiva.desdeJson(
        jsonDecode(datos) as Map<String, dynamic>,
        tokens: ParTokens(
          tokenAcceso: acceso,
          tokenRefresco: refresco,
          expiraEnSegundos: 0,
        ),
      );
    } catch (_) {
      // Guardada por una versión anterior con otro formato: se vuelve a entrar.
      return null;
    }
  }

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
    await _actualizar(
      sesionActual.copiarCon(
        usuario: usuarioActualizado,
        solicitudParticular: solicitud,
      ),
    );
    return solicitud;
  }

  void actualizarEmpresa(EmpresaResumen empresa) {
    final actual = state;
    if (actual == null) return;
    unawaited(_actualizar(actual.copiarCon(empresa: empresa)));
  }

  Future<void> cerrarSesion() async {
    _cerrando = true;
    try {
      await ref.read(proveedorRepositorioAutenticacion).cerrarSesion();
      await ref.read(proveedorAlmacenSesion).limpiar();
      state = null;
    } finally {
      _cerrando = false;
    }
  }

  /// Descarta una sesión que el servidor ya no acepta. Devuelve el rol que
  /// tenía, o `null` si no había sesión o la persona ya la estaba cerrando.
  RolUsuario? descartarVencida() {
    final rol = state?.rolActivo;
    if (rol == null || _cerrando) return null;
    unawaited(ref.read(proveedorAlmacenSesion).limpiar());
    state = null;
    return rol;
  }

  Future<void> _actualizar(SesionActiva sesion) async {
    state = sesion;
    await ref
        .read(proveedorAlmacenSesion)
        .guardarDatosSesion(jsonEncode(sesion.aJson()));
  }

  Future<void> _persistirSesion(SesionActiva sesion) async {
    await ref.read(proveedorAlmacenSesion).guardarTokens(
          tokenAcceso: sesion.tokens.tokenAcceso,
          tokenRefresco: sesion.tokens.tokenRefresco,
        );
    await _actualizar(sesion);
  }
}

/// Proveedor reactivo de la sesión activa (`null` cuando no hay usuario autenticado).
final proveedorSesion = NotifierProvider<ControladorSesion, SesionActiva?>(
  ControladorSesion.new,
);
