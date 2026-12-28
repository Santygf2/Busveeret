/// Roles soportados dentro de la aplicación unificada Busveeret.
///
/// Los valores de serialización coinciden exactamente con
/// `backend/compartido/dominio/roles.py`.
enum RolUsuario {
  pasajero('pasajero', 'Pasajero'),
  conductorParticular('conductor_particular', 'Conductor particular'),
  conductorBus('conductor_bus', 'Conductor de bus'),
  adminEmpresa('admin_empresa', 'Empresa de bus'),
  superadmin('superadmin', 'SuperAdmin');

  const RolUsuario(this.valorApi, this.etiquetaVisible);

  final String valorApi;
  final String etiquetaVisible;

  static RolUsuario desdeApi(String valor) {
    return RolUsuario.values.firstWhere(
      (rol) => rol.valorApi == valor,
      orElse: () => RolUsuario.pasajero,
    );
  }
}

/// Estado de habilitación para operar como Conductor Particular.
enum EstadoConductorParticular {
  noSolicitado('no_solicitado', 'Sin solicitud'),
  pendiente('pendiente', 'En revisión'),
  aprobado('aprobado', 'Aprobado'),
  rechazado('rechazado', 'Requiere corrección');

  const EstadoConductorParticular(this.valorApi, this.etiquetaVisible);

  final String valorApi;
  final String etiquetaVisible;

  static EstadoConductorParticular desdeApi(String valor) {
    return EstadoConductorParticular.values.firstWhere(
      (estado) => estado.valorApi == valor,
      orElse: () => EstadoConductorParticular.noSolicitado,
    );
  }
}

/// Estado operativo y de suscripción Wompi de una Empresa de Bus.
enum EstadoSuscripcionEmpresa {
  pendientePago('pendiente_pago', 'Pendiente de pago'),
  activa('activa', 'Suscripción activa'),
  vencida('vencida', 'Suscripción vencida'),
  suspendida('suspendida', 'Empresa suspendida');

  const EstadoSuscripcionEmpresa(this.valorApi, this.etiquetaVisible);

  final String valorApi;
  final String etiquetaVisible;

  static EstadoSuscripcionEmpresa desdeApi(String valor) {
    return EstadoSuscripcionEmpresa.values.firstWhere(
      (estado) => estado.valorApi == valor,
      orElse: () => EstadoSuscripcionEmpresa.pendientePago,
    );
  }
}

/// Proveedores OAuth soportados por `/autenticacion/oauth`.
enum ProveedorOAuth {
  google('google', 'Google'),
  apple('apple', 'Apple');

  const ProveedorOAuth(this.valorApi, this.etiquetaVisible);

  final String valorApi;
  final String etiquetaVisible;
}

/// Par de tokens JWT devueltos por el backend FastAPI.
class ParTokens {
  const ParTokens({
    required this.tokenAcceso,
    required this.tokenRefresco,
    this.tipoToken = 'bearer',
    required this.expiraEnSegundos,
  });

  final String tokenAcceso;
  final String tokenRefresco;
  final String tipoToken;
  final int expiraEnSegundos;

  factory ParTokens.desdeJson(Map<String, dynamic> json) {
    return ParTokens(
      tokenAcceso: json['token_acceso']?.toString() ?? '',
      tokenRefresco: json['token_refresco']?.toString() ?? '',
      tipoToken: json['tipo_token']?.toString() ?? 'bearer',
      expiraEnSegundos: (json['expira_en_segundos'] as num?)?.toInt() ?? 3600,
    );
  }
}

/// Información del usuario autenticado (Pasajero, Particular, Empresa o SuperAdmin).
class UsuarioAutenticado {
  const UsuarioAutenticado({
    required this.id,
    required this.correo,
    required this.nombreCompleto,
    required this.rolesHabilitados,
    required this.rolActivo,
    required this.estadoConductorParticular,
    this.empresaId,
    this.activo = true,
  });

  final String id;
  final String correo;
  final String nombreCompleto;
  final List<RolUsuario> rolesHabilitados;
  final RolUsuario rolActivo;
  final EstadoConductorParticular estadoConductorParticular;
  final String? empresaId;
  final bool activo;

  factory UsuarioAutenticado.desdeJson(Map<String, dynamic> json) {
    final listaRoles = (json['roles_habilitados'] as List<dynamic>? ?? const [])
        .map((r) => RolUsuario.desdeApi(r.toString()))
        .toList();

    return UsuarioAutenticado(
      id: json['id']?.toString() ?? '',
      correo: json['correo']?.toString() ?? '',
      nombreCompleto: json['nombre_completo']?.toString() ?? '',
      rolesHabilitados: listaRoles.isEmpty ? const [RolUsuario.pasajero] : listaRoles,
      rolActivo: RolUsuario.desdeApi(json['rol_activo']?.toString() ?? 'pasajero'),
      estadoConductorParticular: EstadoConductorParticular.desdeApi(
        json['estado_conductor_particular']?.toString() ?? 'no_solicitado',
      ),
      empresaId: json['empresa_id']?.toString(),
      activo: json['activo'] as bool? ?? true,
    );
  }

  Map<String, dynamic> aJson() => {
    'id': id,
    'correo': correo,
    'nombre_completo': nombreCompleto,
    'roles_habilitados': [for (final rol in rolesHabilitados) rol.valorApi],
    'rol_activo': rolActivo.valorApi,
    'estado_conductor_particular': estadoConductorParticular.valorApi,
    'empresa_id': empresaId,
    'activo': activo,
  };

  UsuarioAutenticado copiarCon({
    RolUsuario? rolActivo,
    EstadoConductorParticular? estadoConductorParticular,
    List<RolUsuario>? rolesHabilitados,
  }) {
    return UsuarioAutenticado(
      id: id,
      correo: correo,
      nombreCompleto: nombreCompleto,
      rolesHabilitados: rolesHabilitados ?? this.rolesHabilitados,
      rolActivo: rolActivo ?? this.rolActivo,
      estadoConductorParticular:
          estadoConductorParticular ?? this.estadoConductorParticular,
      empresaId: empresaId,
      activo: activo,
    );
  }
}

/// Datos públicos y administrativos de una Empresa de Bus.
class EmpresaResumen {
  const EmpresaResumen({
    required this.id,
    required this.razonSocial,
    required this.nit,
    required this.codigoEmpresa,
    required this.correo,
    required this.telefono,
    required this.direccion,
    required this.estadoSuscripcion,
    this.suscripcionVigenteHasta,
    this.motivoSuspension,
  });

  final String id;
  final String razonSocial;
  final String nit;
  final String codigoEmpresa;
  final String correo;
  final String telefono;
  final String direccion;
  final EstadoSuscripcionEmpresa estadoSuscripcion;
  final DateTime? suscripcionVigenteHasta;
  final String? motivoSuspension;

  factory EmpresaResumen.desdeJson(Map<String, dynamic> json) {
    final fechaCruda = json['suscripcion_vigente_hasta']?.toString();
    return EmpresaResumen(
      id: json['id']?.toString() ?? '',
      razonSocial: json['razon_social']?.toString() ?? '',
      nit: json['nit']?.toString() ?? '',
      codigoEmpresa: json['codigo_empresa']?.toString() ?? '',
      correo: json['correo']?.toString() ?? '',
      telefono: json['telefono']?.toString() ?? '',
      direccion: json['direccion']?.toString() ?? '',
      estadoSuscripcion: EstadoSuscripcionEmpresa.desdeApi(
        json['estado_suscripcion']?.toString() ?? 'pendiente_pago',
      ),
      suscripcionVigenteHasta:
          fechaCruda == null ? null : DateTime.tryParse(fechaCruda),
      motivoSuspension: json['motivo_suspension']?.toString(),
    );
  }

  Map<String, dynamic> aJson() => {
    'id': id,
    'razon_social': razonSocial,
    'nit': nit,
    'codigo_empresa': codigoEmpresa,
    'correo': correo,
    'telefono': telefono,
    'direccion': direccion,
    'estado_suscripcion': estadoSuscripcion.valorApi,
    'suscripcion_vigente_hasta': suscripcionVigenteHasta?.toIso8601String(),
    'motivo_suspension': motivoSuspension,
  };
}

/// Información de sesión simplificada para Conductor de Bus.
class ConductorBusAutenticado {
  const ConductorBusAutenticado({
    required this.conductorId,
    required this.nombre,
    required this.cedula,
    required this.empresaId,
    required this.codigoEmpresa,
  });

  final String conductorId;
  final String nombre;
  final String cedula;
  final String empresaId;
  final String codigoEmpresa;

  factory ConductorBusAutenticado.desdeJson(Map<String, dynamic> json) {
    return ConductorBusAutenticado(
      conductorId: json['conductor_id']?.toString() ?? '',
      nombre: json['nombre']?.toString() ?? '',
      cedula: json['cedula']?.toString() ?? '',
      empresaId: json['empresa_id']?.toString() ?? '',
      codigoEmpresa: json['codigo_empresa']?.toString() ?? '',
    );
  }

  Map<String, dynamic> aJson() => {
    'conductor_id': conductorId,
    'nombre': nombre,
    'cedula': cedula,
    'empresa_id': empresaId,
    'codigo_empresa': codigoEmpresa,
  };
}

/// Confirmación del envío de un código OTP al correo electrónico.
class RespuestaSolicitudOtp {
  const RespuestaSolicitudOtp({
    required this.mensaje,
    required this.expiraEnSegundos,
    this.codigoDemo,
  });

  final String mensaje;
  final int expiraEnSegundos;

  /// Solo se informa en modo simulado local para facilitar pruebas sin SMTP.
  final String? codigoDemo;
}

/// Estado de una solicitud de revisión documental ante SuperAdmin.
enum EstadoSolicitudAprobacion {
  pendiente('pendiente', 'En revisión'),
  aprobada('aprobada', 'Aprobada'),
  rechazada('rechazada', 'Rechazada');

  const EstadoSolicitudAprobacion(this.valorApi, this.etiquetaVisible);

  final String valorApi;
  final String etiquetaVisible;

  static EstadoSolicitudAprobacion desdeApi(String valor) {
    return EstadoSolicitudAprobacion.values.firstWhere(
      (estado) => estado.valorApi == valor,
      orElse: () => EstadoSolicitudAprobacion.pendiente,
    );
  }
}

/// Los 5 certificados obligatorios para postularse como Conductor Particular.
enum TipoCertificadoParticular {
  licencia(
    'licencia',
    'Licencia de conducción',
    'Foto nítida y vigente de tu licencia de conducción.',
  ),
  soat(
    'soat',
    'SOAT vigente',
    'Comprobante o captura legible de la póliza SOAT activa.',
  ),
  tarjetaPropiedad(
    'tarjeta_propiedad',
    'Tarjeta de propiedad',
    'Documento de propiedad del vehículo que vas a registrar.',
  ),
  antecedentes(
    'antecedentes',
    'Certificado de antecedentes',
    'Certificado reciente de antecedentes judiciales.',
  ),
  foto(
    'foto',
    'Foto del conductor',
    'Fotografía frontal con buena iluminación y rostro visible.',
  );

  const TipoCertificadoParticular(
    this.claveApi,
    this.titulo,
    this.descripcion,
  );

  final String claveApi;
  final String titulo;
  final String descripcion;
}

/// Archivo seleccionado localmente antes de subirlo al backend.
class ArchivoCertificadoLocal {
  const ArchivoCertificadoLocal({
    required this.tipo,
    required this.nombreArchivo,
    required this.bytes,
  });

  final TipoCertificadoParticular tipo;
  final String nombreArchivo;
  final List<int> bytes;
}

/// Metadatos de un certificado ya almacenado por el backend.
class DocumentoCertificado {
  const DocumentoCertificado({
    required this.tipo,
    required this.url,
    required this.hashSha256,
    required this.nombreArchivo,
  });

  final String tipo;
  final String url;
  final String hashSha256;
  final String nombreArchivo;

  factory DocumentoCertificado.desdeJson(Map<String, dynamic> json) {
    return DocumentoCertificado(
      tipo: json['tipo']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      hashSha256: json['hash_sha256']?.toString() ?? '',
      nombreArchivo: json['nombre_archivo']?.toString() ?? '',
    );
  }
}

/// Solicitud de aprobación de Conductor Particular revisada por SuperAdmin.
class SolicitudAprobacion {
  const SolicitudAprobacion({
    required this.id,
    required this.usuarioId,
    required this.documentos,
    required this.estado,
    this.motivoRechazo,
    this.revisadoPor,
    this.fechaRevision,
    required this.creadaEn,
  });

  final String id;
  final String usuarioId;
  final List<DocumentoCertificado> documentos;
  final EstadoSolicitudAprobacion estado;
  final String? motivoRechazo;
  final String? revisadoPor;
  final DateTime? fechaRevision;
  final DateTime creadaEn;

  factory SolicitudAprobacion.desdeJson(Map<String, dynamic> json) {
    final docs = (json['documentos'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(DocumentoCertificado.desdeJson)
        .toList();
    final fechaRev = json['fecha_revision']?.toString();
    final fechaCreacion = json['creada_en']?.toString();

    return SolicitudAprobacion(
      id: json['id']?.toString() ?? '',
      usuarioId: json['usuario_id']?.toString() ?? '',
      documentos: docs,
      estado: EstadoSolicitudAprobacion.desdeApi(
        json['estado']?.toString() ?? 'pendiente',
      ),
      motivoRechazo: json['motivo_rechazo']?.toString(),
      revisadoPor: json['revisado_por']?.toString(),
      fechaRevision: fechaRev == null ? null : DateTime.tryParse(fechaRev),
      creadaEn: fechaCreacion == null
          ? DateTime.now()
          : (DateTime.tryParse(fechaCreacion) ?? DateTime.now()),
    );
  }
}

/// Estado unificado de sesión autenticada en Busveeret.
class SesionActiva {
  const SesionActiva({
    required this.rolActivo,
    required this.tokens,
    this.usuario,
    this.conductorBus,
    this.empresa,
    this.solicitudParticular,
  });

  final RolUsuario rolActivo;
  final ParTokens tokens;
  final UsuarioAutenticado? usuario;
  final ConductorBusAutenticado? conductorBus;
  final EmpresaResumen? empresa;
  final SolicitudAprobacion? solicitudParticular;

  /// Reconstruye la sesión guardada en el dispositivo. Los tokens se guardan
  /// aparte porque cambian en cada renovación.
  factory SesionActiva.desdeJson(
    Map<String, dynamic> json, {
    required ParTokens tokens,
  }) {
    T? leer<T>(String clave, T Function(Map<String, dynamic>) convertir) {
      final valor = json[clave];
      return valor is Map<String, dynamic> ? convertir(valor) : null;
    }

    return SesionActiva(
      rolActivo: RolUsuario.values.firstWhere(
        (rol) => rol.valorApi == json['rol_activo'],
      ),
      tokens: tokens,
      usuario: leer('usuario', UsuarioAutenticado.desdeJson),
      conductorBus: leer('conductor_bus', ConductorBusAutenticado.desdeJson),
      empresa: leer('empresa', EmpresaResumen.desdeJson),
    );
  }

  Map<String, dynamic> aJson() => {
    'rol_activo': rolActivo.valorApi,
    'usuario': usuario?.aJson(),
    'conductor_bus': conductorBus?.aJson(),
    'empresa': empresa?.aJson(),
  };

  String get nombreVisible =>
      usuario?.nombreCompleto ?? conductorBus?.nombre ?? 'Usuario Busveeret';

  String get identificadorPrincipal =>
      usuario?.correo ??
      (conductorBus != null ? 'C.C. ${conductorBus!.cedula}' : '');

  SesionActiva copiarCon({
    RolUsuario? rolActivo,
    ParTokens? tokens,
    UsuarioAutenticado? usuario,
    EmpresaResumen? empresa,
    SolicitudAprobacion? solicitudParticular,
  }) {
    return SesionActiva(
      rolActivo: rolActivo ?? this.rolActivo,
      tokens: tokens ?? this.tokens,
      usuario: usuario ?? this.usuario,
      conductorBus: conductorBus,
      empresa: empresa ?? this.empresa,
      solicitudParticular: solicitudParticular ?? this.solicitudParticular,
    );
  }
}
