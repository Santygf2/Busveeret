import '../../../nucleo/red/cliente_api.dart';
import '../../../nucleo/validadores/validadores_formulario.dart';
import '../modelos/modelos_autenticacion.dart';

/// Puerto de datos para los flujos de autenticación multi-rol y registro empresarial.
abstract class RepositorioAutenticacion {
  Future<RespuestaSolicitudOtp> solicitarOtp({required String correo});

  Future<SesionActiva> registrarUsuario({
    required String correo,
    required String contrasena,
    required String nombreCompleto,
    required String codigoOtp,
  });

  Future<SesionActiva> iniciarSesionCorreo({
    required String correo,
    required String contrasena,
    String? codigoOtp,
  });

  Future<SesionActiva> iniciarSesionOAuth({
    required ProveedorOAuth proveedor,
    required String tokenId,
  });

  Future<SesionActiva> iniciarSesionConductorBus({
    required String cedula,
    required String codigoEmpresa,
  });

  Future<SesionActiva> registrarEmpresa({
    required String razonSocial,
    required String nit,
    required String correoCorporativo,
    required String contrasena,
    required String telefono,
    required String direccion,
  });

  Future<SesionActiva> alternarPerfil({
    required SesionActiva sesionActual,
    required RolUsuario rolDestino,
  });

  Future<SolicitudAprobacion> enviarSolicitudConductorParticular({
    required SesionActiva sesionActual,
    required Map<TipoCertificadoParticular, ArchivoCertificadoLocal> archivos,
  });

  Future<void> cerrarSesion();
}

/// Adaptador HTTP conectado a los endpoints REST del microservicio `autenticacion_core`.
class RepositorioAutenticacionHttp implements RepositorioAutenticacion {
  RepositorioAutenticacionHttp({required this.clienteApi});

  final ClienteApi clienteApi;

  @override
  Future<RespuestaSolicitudOtp> solicitarOtp({required String correo}) async {
    final respuesta = await clienteApi.enviarPost(
      '/autenticacion/otp/solicitar',
      incluirAutorizacion: false,
      cuerpo: {'correo': ValidadoresFormulario.normalizarCorreo(correo)},
    );
    return RespuestaSolicitudOtp(
      mensaje: respuesta['mensaje']?.toString() ??
          'Código OTP enviado al correo electrónico.',
      expiraEnSegundos: (respuesta['expira_en_segundos'] as num?)?.toInt() ?? 300,
    );
  }

  @override
  Future<SesionActiva> registrarUsuario({
    required String correo,
    required String contrasena,
    required String nombreCompleto,
    required String codigoOtp,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/autenticacion/registro',
      incluirAutorizacion: false,
      cuerpo: {
        'correo': ValidadoresFormulario.normalizarCorreo(correo),
        'contrasena': contrasena,
        'nombre_completo': nombreCompleto.trim(),
        'codigo_otp': ValidadoresFormulario.soloDigitos(codigoOtp),
      },
    );
    return _mapearSesionUsuario(respuesta);
  }

  @override
  Future<SesionActiva> iniciarSesionCorreo({
    required String correo,
    required String contrasena,
    String? codigoOtp,
  }) async {
    final cuerpo = <String, dynamic>{
      'correo': ValidadoresFormulario.normalizarCorreo(correo),
      'contrasena': contrasena,
    };
    if (codigoOtp != null && codigoOtp.trim().isNotEmpty) {
      cuerpo['codigo_otp'] = ValidadoresFormulario.soloDigitos(codigoOtp);
    }
    final respuesta = await clienteApi.enviarPost(
      '/autenticacion/iniciar-sesion',
      incluirAutorizacion: false,
      cuerpo: cuerpo,
    );
    return _mapearSesionUsuario(respuesta);
  }

  @override
  Future<SesionActiva> iniciarSesionOAuth({
    required ProveedorOAuth proveedor,
    required String tokenId,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/autenticacion/oauth',
      incluirAutorizacion: false,
      cuerpo: {
        'proveedor': proveedor.valorApi,
        'token_id': tokenId,
      },
    );
    return _mapearSesionUsuario(respuesta);
  }

  @override
  Future<SesionActiva> iniciarSesionConductorBus({
    required String cedula,
    required String codigoEmpresa,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/autenticacion/conductor-bus',
      incluirAutorizacion: false,
      cuerpo: {
        'cedula': ValidadoresFormulario.soloDigitos(cedula),
        'codigo_empresa': ValidadoresFormulario.normalizarCodigoEmpresa(codigoEmpresa),
      },
    );
    final conductor = ConductorBusAutenticado.desdeJson(respuesta);
    final tokens = ParTokens.desdeJson(
      (respuesta['tokens'] as Map<String, dynamic>?) ?? const {},
    );
    return SesionActiva(
      rolActivo: RolUsuario.conductorBus,
      tokens: tokens,
      conductorBus: conductor,
    );
  }

  @override
  Future<SesionActiva> registrarEmpresa({
    required String razonSocial,
    required String nit,
    required String correoCorporativo,
    required String contrasena,
    required String telefono,
    required String direccion,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/empresas/registro',
      incluirAutorizacion: false,
      cuerpo: {
        'razon_social': razonSocial.trim(),
        'nit': nit.trim(),
        'correo_corporativo': ValidadoresFormulario.normalizarCorreo(correoCorporativo),
        'contrasena': contrasena,
        'telefono': ValidadoresFormulario.sanitizarTelefono(telefono),
        'direccion': direccion.trim(),
      },
    );
    final empresa = EmpresaResumen.desdeJson(
      (respuesta['empresa'] as Map<String, dynamic>?) ?? const {},
    );
    final usuarioAdmin = UsuarioAutenticado.desdeJson(
      (respuesta['usuario_admin'] as Map<String, dynamic>?) ?? const {},
    );
    final tokens = ParTokens.desdeJson(
      (respuesta['tokens'] as Map<String, dynamic>?) ?? const {},
    );
    return SesionActiva(
      rolActivo: usuarioAdmin.rolActivo,
      tokens: tokens,
      usuario: usuarioAdmin,
      empresa: empresa,
    );
  }

  @override
  Future<SesionActiva> alternarPerfil({
    required SesionActiva sesionActual,
    required RolUsuario rolDestino,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/autenticacion/alternar-perfil',
      cuerpo: {'rol_destino': rolDestino.valorApi},
    );
    final nuevaSesion = _mapearSesionUsuario(respuesta);
    return nuevaSesion.copiarCon(
      empresa: sesionActual.empresa,
      solicitudParticular: sesionActual.solicitudParticular,
    );
  }

  @override
  Future<SolicitudAprobacion> enviarSolicitudConductorParticular({
    required SesionActiva sesionActual,
    required Map<TipoCertificadoParticular, ArchivoCertificadoLocal> archivos,
  }) async {
    final mapaArchivos = <String, ({String nombreArchivo, List<int> bytes})>{};
    for (final tipo in TipoCertificadoParticular.values) {
      final archivo = archivos[tipo];
      if (archivo == null || archivo.bytes.isEmpty) {
        throw ExcepcionApi(
          mensaje: 'Falta adjuntar el certificado obligatorio: ${tipo.titulo}.',
          codigoEstado: 400,
          codigoInterno: 'CERTIFICADO_FALTANTE',
        );
      }
      mapaArchivos[tipo.claveApi] = (
        nombreArchivo: archivo.nombreArchivo,
        bytes: archivo.bytes,
      );
    }

    final respuesta = await clienteApi.enviarMultipart(
      '/autenticacion/solicitud-conductor-particular',
      archivos: mapaArchivos,
    );
    return SolicitudAprobacion.desdeJson(respuesta);
  }

  @override
  Future<void> cerrarSesion() async {
    try {
      await clienteApi.enviarPost('/autenticacion/cerrar-sesion');
    } catch (_) {
      // Si el token ya expiró o no hay red, se limpia la sesión local igualmente.
    }
  }

  SesionActiva _mapearSesionUsuario(Map<String, dynamic> respuesta) {
    final usuario = UsuarioAutenticado.desdeJson(
      (respuesta['usuario'] as Map<String, dynamic>?) ?? const {},
    );
    final tokens = ParTokens.desdeJson(
      (respuesta['tokens'] as Map<String, dynamic>?) ?? const {},
    );
    return SesionActiva(
      rolActivo: usuario.rolActivo,
      tokens: tokens,
      usuario: usuario,
    );
  }
}

class _RegistroUsuarioSimulado {
  const _RegistroUsuarioSimulado({
    required this.usuario,
    required this.contrasena,
  });

  final UsuarioAutenticado usuario;
  final String contrasena;
}

class _RegistroConductorBusSimulado {
  const _RegistroConductorBusSimulado({
    required this.conductor,
    required this.empresaActiva,
  });

  final ConductorBusAutenticado conductor;
  final bool empresaActiva;
}

/// Adaptador simulado en memoria con los mismos contratos y reglas de negocio
/// que `autenticacion_core`, útil para desarrollo y pruebas de interfaz sin BD.
class RepositorioAutenticacionSimulado implements RepositorioAutenticacion {
  RepositorioAutenticacionSimulado({
    this.retardoSimulado = const Duration(milliseconds: 220),
  }) {
    _sembrarDatosIniciales();
  }

  final Duration retardoSimulado;
  final Map<String, _RegistroUsuarioSimulado> _usuariosPorCorreo = {};
  final Map<String, SolicitudAprobacion> _solicitudesPorUsuario = {};
  final Map<String, EmpresaResumen> _empresasPorId = {};
  final Set<String> _nitsRegistrados = {};
  final Map<String, String> _otpPorCorreo = {};
  final List<_RegistroConductorBusSimulado> _conductoresBus = [];
  int _secuenciaId = 100;

  static const String codigoOtpSimulado = '123456';

  void _sembrarDatosIniciales() {
    const empresaActiva = EmpresaResumen(
      id: 'emp-001',
      razonSocial: 'Transportes del Valle S.A.S.',
      nit: '900123456-7',
      codigoEmpresa: 'BUS-A1B2C3',
      correo: 'admin@transvalle.co',
      telefono: '+573001112233',
      direccion: 'Calle 10 # 20-30, Cali',
      estadoSuscripcion: EstadoSuscripcionEmpresa.activa,
    );
    const empresaPendiente = EmpresaResumen(
      id: 'emp-002',
      razonSocial: 'Expreso Sabana Ltda.',
      nit: '901987654-3',
      codigoEmpresa: 'BUS-PAGO01',
      correo: 'operaciones@expresosabana.co',
      telefono: '+573104445566',
      direccion: 'Carrera 15 # 45-12, Bogotá',
      estadoSuscripcion: EstadoSuscripcionEmpresa.pendientePago,
    );

    _empresasPorId[empresaActiva.id] = empresaActiva;
    _empresasPorId[empresaPendiente.id] = empresaPendiente;
    _nitsRegistrados.addAll([empresaActiva.nit, empresaPendiente.nit]);

    _usuariosPorCorreo['camila@busveeret.co'] = const _RegistroUsuarioSimulado(
      contrasena: 'ClaveSegura2026!',
      usuario: UsuarioAutenticado(
        id: 'usr-pasajero-01',
        correo: 'camila@busveeret.co',
        nombreCompleto: 'Camila Pérez',
        rolesHabilitados: [RolUsuario.pasajero, RolUsuario.conductorParticular],
        rolActivo: RolUsuario.pasajero,
        estadoConductorParticular: EstadoConductorParticular.aprobado,
      ),
    );

    _usuariosPorCorreo['mateo@busveeret.co'] = const _RegistroUsuarioSimulado(
      contrasena: 'ClaveSegura2026!',
      usuario: UsuarioAutenticado(
        id: 'usr-pasajero-02',
        correo: 'mateo@busveeret.co',
        nombreCompleto: 'Mateo Ríos',
        rolesHabilitados: [RolUsuario.pasajero],
        rolActivo: RolUsuario.pasajero,
        estadoConductorParticular: EstadoConductorParticular.noSolicitado,
      ),
    );

    _usuariosPorCorreo['laura@busveeret.co'] = const _RegistroUsuarioSimulado(
      contrasena: 'ClaveSegura2026!',
      usuario: UsuarioAutenticado(
        id: 'usr-pasajero-03',
        correo: 'laura@busveeret.co',
        nombreCompleto: 'Laura Gómez',
        rolesHabilitados: [RolUsuario.pasajero],
        rolActivo: RolUsuario.pasajero,
        estadoConductorParticular: EstadoConductorParticular.rechazado,
      ),
    );

    _solicitudesPorUsuario['usr-pasajero-03'] = SolicitudAprobacion(
      id: 'sol-003',
      usuarioId: 'usr-pasajero-03',
      documentos: const [
        DocumentoCertificado(
          tipo: 'soat',
          url: 'local://soat_laura.jpg',
          hashSha256: 'abc123',
          nombreArchivo: 'soat_laura.jpg',
        ),
      ],
      estado: EstadoSolicitudAprobacion.rechazada,
      motivoRechazo:
          'El SOAT cargado se encuentra vencido. Sube una imagen vigente para volver a enviarlo.',
      revisadoPor: 'usr-superadmin-01',
      fechaRevision: DateTime(2026, 12, 16, 14, 30),
      creadaEn: DateTime(2026, 12, 15, 10, 0),
    );

    _usuariosPorCorreo['admin@transvalle.co'] = const _RegistroUsuarioSimulado(
      contrasena: 'EmpresaSegura2026!',
      usuario: UsuarioAutenticado(
        id: 'usr-empresa-01',
        correo: 'admin@transvalle.co',
        nombreCompleto: 'Transportes del Valle S.A.S.',
        rolesHabilitados: [RolUsuario.adminEmpresa],
        rolActivo: RolUsuario.adminEmpresa,
        estadoConductorParticular: EstadoConductorParticular.noSolicitado,
        empresaId: 'emp-001',
      ),
    );

    _usuariosPorCorreo['superadmin@busveeret.co'] = const _RegistroUsuarioSimulado(
      contrasena: 'SuperAdmin2026!',
      usuario: UsuarioAutenticado(
        id: 'usr-superadmin-01',
        correo: 'superadmin@busveeret.co',
        nombreCompleto: 'SuperAdmin Busveeret',
        rolesHabilitados: [RolUsuario.superadmin],
        rolActivo: RolUsuario.superadmin,
        estadoConductorParticular: EstadoConductorParticular.noSolicitado,
      ),
    );

    _conductoresBus.addAll(const [
      _RegistroConductorBusSimulado(
        empresaActiva: true,
        conductor: ConductorBusAutenticado(
          conductorId: 'cb-001',
          nombre: 'Jairo Ramírez',
          cedula: '1020304050',
          empresaId: 'emp-001',
          codigoEmpresa: 'BUS-A1B2C3',
        ),
      ),
      _RegistroConductorBusSimulado(
        empresaActiva: false,
        conductor: ConductorBusAutenticado(
          conductorId: 'cb-002',
          nombre: 'Andrés Molina',
          cedula: '1098765432',
          empresaId: 'emp-002',
          codigoEmpresa: 'BUS-PAGO01',
        ),
      ),
    ]);
  }

  Future<void> _esperar() async {
    if (retardoSimulado > Duration.zero) {
      await Future<void>.delayed(retardoSimulado);
    }
  }

  ParTokens _crearTokens(String sujeto) {
    return ParTokens(
      tokenAcceso: 'sim-acceso-$sujeto-${DateTime.now().millisecondsSinceEpoch}',
      tokenRefresco: 'sim-refresco-$sujeto',
      expiraEnSegundos: 3600,
    );
  }

  @override
  Future<RespuestaSolicitudOtp> solicitarOtp({required String correo}) async {
    await _esperar();
    final correoLimpio = ValidadoresFormulario.normalizarCorreo(correo);
    _otpPorCorreo[correoLimpio] = codigoOtpSimulado;
    return const RespuestaSolicitudOtp(
      mensaje: 'Código OTP enviado al correo electrónico.',
      expiraEnSegundos: 300,
      codigoDemo: codigoOtpSimulado,
    );
  }

  @override
  Future<SesionActiva> registrarUsuario({
    required String correo,
    required String contrasena,
    required String nombreCompleto,
    required String codigoOtp,
  }) async {
    await _esperar();
    final correoLimpio = ValidadoresFormulario.normalizarCorreo(correo);
    if (_usuariosPorCorreo.containsKey(correoLimpio)) {
      throw const ExcepcionApi(
        mensaje: 'Ya existe una cuenta registrada con ese correo electrónico.',
        codigoEstado: 409,
        codigoInterno: 'CORREO_DUPLICADO',
      );
    }
    final otpEsperado = _otpPorCorreo[correoLimpio] ?? codigoOtpSimulado;
    if (ValidadoresFormulario.soloDigitos(codigoOtp) != otpEsperado) {
      throw const ExcepcionApi(
        mensaje: 'El código OTP no es válido o ya expiró. Solicita uno nuevo.',
        codigoEstado: 401,
        codigoInterno: 'OTP_INVALIDO',
      );
    }

    _secuenciaId += 1;
    final usuario = UsuarioAutenticado(
      id: 'usr-$_secuenciaId',
      correo: correoLimpio,
      nombreCompleto: nombreCompleto.trim(),
      rolesHabilitados: const [RolUsuario.pasajero],
      rolActivo: RolUsuario.pasajero,
      estadoConductorParticular: EstadoConductorParticular.noSolicitado,
    );
    _usuariosPorCorreo[correoLimpio] = _RegistroUsuarioSimulado(
      usuario: usuario,
      contrasena: contrasena,
    );
    _otpPorCorreo.remove(correoLimpio);

    return SesionActiva(
      rolActivo: usuario.rolActivo,
      tokens: _crearTokens(usuario.id),
      usuario: usuario,
    );
  }

  @override
  Future<SesionActiva> iniciarSesionCorreo({
    required String correo,
    required String contrasena,
    String? codigoOtp,
  }) async {
    await _esperar();
    final correoLimpio = ValidadoresFormulario.normalizarCorreo(correo);
    final registro = _usuariosPorCorreo[correoLimpio];
    if (registro == null || registro.contrasena != contrasena) {
      throw const ExcepcionApi(
        mensaje: 'Correo o contraseña incorrectos. Verifica tus datos e inténtalo de nuevo.',
        codigoEstado: 401,
        codigoInterno: 'CREDENCIALES_INVALIDAS',
      );
    }

    if (registro.usuario.rolActivo == RolUsuario.adminEmpresa) {
      final otpLimpio = ValidadoresFormulario.soloDigitos(codigoOtp ?? '');
      final otpEsperado = _otpPorCorreo[correoLimpio] ?? codigoOtpSimulado;
      if (otpLimpio.isEmpty || otpLimpio != otpEsperado) {
        throw const ExcepcionApi(
          mensaje: 'Las cuentas de empresa requieren un código OTP vigente para ingresar.',
          codigoEstado: 401,
          codigoInterno: 'OTP_REQUERIDO',
        );
      }
      _otpPorCorreo.remove(correoLimpio);
    }

    final empresa = registro.usuario.empresaId != null
        ? _empresasPorId[registro.usuario.empresaId!]
        : null;

    return SesionActiva(
      rolActivo: registro.usuario.rolActivo,
      tokens: _crearTokens(registro.usuario.id),
      usuario: registro.usuario,
      empresa: empresa,
      solicitudParticular: _solicitudesPorUsuario[registro.usuario.id],
    );
  }

  @override
  Future<SesionActiva> iniciarSesionOAuth({
    required ProveedorOAuth proveedor,
    required String tokenId,
  }) async {
    await _esperar();
    final esEmpresa = tokenId.contains('empresa');
    if (esEmpresa) {
      final empresa = _empresasPorId['emp-001']!;
      final usuario = _usuariosPorCorreo['admin@transvalle.co']!.usuario;
      return SesionActiva(
        rolActivo: usuario.rolActivo,
        tokens: _crearTokens('${usuario.id}-${proveedor.valorApi}'),
        usuario: usuario,
        empresa: empresa,
      );
    }
    final usuario = _usuariosPorCorreo['camila@busveeret.co']!.usuario;
    return SesionActiva(
      rolActivo: usuario.rolActivo,
      tokens: _crearTokens('${usuario.id}-${proveedor.valorApi}'),
      usuario: usuario,
    );
  }

  @override
  Future<SesionActiva> iniciarSesionConductorBus({
    required String cedula,
    required String codigoEmpresa,
  }) async {
    await _esperar();
    final cedulaLimpia = ValidadoresFormulario.soloDigitos(cedula);
    final codigoLimpio = ValidadoresFormulario.normalizarCodigoEmpresa(codigoEmpresa);

    final coincidencia = _conductoresBus.where(
      (item) =>
          item.conductor.cedula == cedulaLimpia &&
          item.conductor.codigoEmpresa == codigoLimpio,
    );

    if (coincidencia.isEmpty) {
      throw const ExcepcionApi(
        mensaje: 'No encontramos un conductor con esa cédula y código de empresa.',
        codigoEstado: 401,
        codigoInterno: 'CONDUCTOR_NO_AUTORIZADO',
      );
    }

    final registro = coincidencia.first;
    if (!registro.empresaActiva) {
      throw const ExcepcionApi(
        mensaje: 'La suscripción de tu empresa no está activa en Wompi. Contacta al administrador.',
        codigoEstado: 403,
        codigoInterno: 'SUSCRIPCION_INACTIVA',
      );
    }

    return SesionActiva(
      rolActivo: RolUsuario.conductorBus,
      tokens: _crearTokens(registro.conductor.conductorId),
      conductorBus: registro.conductor,
      empresa: _empresasPorId[registro.conductor.empresaId],
    );
  }

  @override
  Future<SesionActiva> registrarEmpresa({
    required String razonSocial,
    required String nit,
    required String correoCorporativo,
    required String contrasena,
    required String telefono,
    required String direccion,
  }) async {
    await _esperar();
    final nitLimpio = nit.trim().replaceAll('.', '').replaceAll(' ', '');
    final correoLimpio = ValidadoresFormulario.normalizarCorreo(correoCorporativo);

    if (_nitsRegistrados.contains(nitLimpio)) {
      throw const ExcepcionApi(
        mensaje: 'Ese NIT ya está registrado en Busveeret.',
        codigoEstado: 409,
        codigoInterno: 'NIT_DUPLICADO',
      );
    }
    if (_usuariosPorCorreo.containsKey(correoLimpio)) {
      throw const ExcepcionApi(
        mensaje: 'Ya existe una cuenta registrada con ese correo corporativo.',
        codigoEstado: 409,
        codigoInterno: 'CORREO_DUPLICADO',
      );
    }

    _secuenciaId += 1;
    final empresaId = 'emp-$_secuenciaId';
    final codigoEmpresa = 'BUS-${(_secuenciaId * 73).toRadixString(36).toUpperCase().padLeft(6, '0').substring(0, 6)}';

    final empresa = EmpresaResumen(
      id: empresaId,
      razonSocial: razonSocial.trim(),
      nit: nitLimpio,
      codigoEmpresa: codigoEmpresa,
      correo: correoLimpio,
      telefono: ValidadoresFormulario.sanitizarTelefono(telefono),
      direccion: direccion.trim(),
      estadoSuscripcion: EstadoSuscripcionEmpresa.pendientePago,
    );
    final usuarioAdmin = UsuarioAutenticado(
      id: 'usr-admin-$_secuenciaId',
      correo: correoLimpio,
      nombreCompleto: razonSocial.trim(),
      rolesHabilitados: const [RolUsuario.adminEmpresa],
      rolActivo: RolUsuario.adminEmpresa,
      estadoConductorParticular: EstadoConductorParticular.noSolicitado,
      empresaId: empresaId,
    );

    _nitsRegistrados.add(nitLimpio);
    _empresasPorId[empresaId] = empresa;
    _usuariosPorCorreo[correoLimpio] = _RegistroUsuarioSimulado(
      usuario: usuarioAdmin,
      contrasena: contrasena,
    );

    return SesionActiva(
      rolActivo: RolUsuario.adminEmpresa,
      tokens: _crearTokens(usuarioAdmin.id),
      usuario: usuarioAdmin,
      empresa: empresa,
    );
  }

  @override
  Future<SesionActiva> alternarPerfil({
    required SesionActiva sesionActual,
    required RolUsuario rolDestino,
  }) async {
    await _esperar();
    final usuario = sesionActual.usuario;
    if (usuario == null) {
      throw const ExcepcionApi(
        mensaje: 'Solo las cuentas generales pueden alternar entre Pasajero y Conductor Particular.',
        codigoEstado: 403,
      );
    }

    if (rolDestino == RolUsuario.conductorParticular &&
        usuario.estadoConductorParticular != EstadoConductorParticular.aprobado) {
      final mensaje = switch (usuario.estadoConductorParticular) {
        EstadoConductorParticular.pendiente =>
          'Tus certificados están en revisión por SuperAdmin. Te habilitaremos apenas sean aprobados.',
        EstadoConductorParticular.rechazado =>
          'Tu solicitud anterior fue rechazada. Corrige y vuelve a subir tus certificados.',
        _ =>
          'Aún no tienes aprobación como conductor particular. Sube tus 5 certificados para postularte.',
      };
      throw ExcepcionApi(
        mensaje: mensaje,
        codigoEstado: 403,
        codigoInterno: 'CONDUCTOR_NO_APROBADO',
      );
    }

    final usuarioActualizado = usuario.copiarCon(rolActivo: rolDestino);
    final registroPrevio = _usuariosPorCorreo[usuario.correo];
    if (registroPrevio != null) {
      _usuariosPorCorreo[usuario.correo] = _RegistroUsuarioSimulado(
        usuario: usuarioActualizado,
        contrasena: registroPrevio.contrasena,
      );
    }

    return sesionActual.copiarCon(
      rolActivo: rolDestino,
      usuario: usuarioActualizado,
      tokens: _crearTokens('${usuario.id}-${rolDestino.valorApi}'),
    );
  }

  @override
  Future<SolicitudAprobacion> enviarSolicitudConductorParticular({
    required SesionActiva sesionActual,
    required Map<TipoCertificadoParticular, ArchivoCertificadoLocal> archivos,
  }) async {
    await _esperar();
    final usuario = sesionActual.usuario;
    if (usuario == null) {
      throw const ExcepcionApi(
        mensaje: 'Debes iniciar sesión con una cuenta general para subir certificados.',
        codigoEstado: 401,
      );
    }

    final documentos = <DocumentoCertificado>[];
    for (final tipo in TipoCertificadoParticular.values) {
      final archivo = archivos[tipo];
      if (archivo == null || archivo.bytes.isEmpty) {
        throw ExcepcionApi(
          mensaje: 'Falta adjuntar el certificado obligatorio: ${tipo.titulo}.',
          codigoEstado: 400,
          codigoInterno: 'CERTIFICADO_FALTANTE',
        );
      }
      documentos.add(
        DocumentoCertificado(
          tipo: tipo.claveApi,
          url: 'local://certificados/${usuario.id}/${archivo.nombreArchivo}',
          hashSha256: 'sim-${archivo.bytes.length}-${tipo.claveApi}',
          nombreArchivo: archivo.nombreArchivo,
        ),
      );
    }

    _secuenciaId += 1;
    final solicitud = SolicitudAprobacion(
      id: 'sol-$_secuenciaId',
      usuarioId: usuario.id,
      documentos: documentos,
      estado: EstadoSolicitudAprobacion.pendiente,
      creadaEn: DateTime.now(),
    );
    _solicitudesPorUsuario[usuario.id] = solicitud;

    final registroPrevio = _usuariosPorCorreo[usuario.correo];
    if (registroPrevio != null) {
      _usuariosPorCorreo[usuario.correo] = _RegistroUsuarioSimulado(
        usuario: usuario.copiarCon(
          estadoConductorParticular: EstadoConductorParticular.pendiente,
        ),
        contrasena: registroPrevio.contrasena,
      );
    }

    return solicitud;
  }

  @override
  Future<void> cerrarSesion() async {
    await _esperar();
  }
}
