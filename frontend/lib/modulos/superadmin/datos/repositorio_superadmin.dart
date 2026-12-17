import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../nucleo/proveedores_nucleo.dart';
import '../../../nucleo/red/cliente_api.dart';
import '../../autenticacion/modelos/modelos_autenticacion.dart';

/// Puerto de datos para el panel in-app de SuperAdmin (`/superadmin/*`).
abstract class RepositorioSuperAdmin {
  Future<List<SolicitudAprobacion>> listarSolicitudesConductores({
    EstadoSolicitudAprobacion? estado,
  });

  Future<SolicitudAprobacion> aprobarSolicitud(String solicitudId);

  Future<SolicitudAprobacion> rechazarSolicitud({
    required String solicitudId,
    required String motivoRechazo,
  });

  Future<List<EmpresaResumen>> listarEmpresas({
    EstadoSuscripcionEmpresa? estado,
  });

  Future<EmpresaResumen> suspenderEmpresa({
    required String empresaId,
    required String motivo,
  });

  Future<EmpresaResumen> reactivarEmpresa(String empresaId);
}

/// Adaptador HTTP conectado al router `/superadmin` de `autenticacion_core`.
class RepositorioSuperAdminHttp implements RepositorioSuperAdmin {
  RepositorioSuperAdminHttp({required this.clienteApi});

  final ClienteApi clienteApi;

  @override
  Future<List<SolicitudAprobacion>> listarSolicitudesConductores({
    EstadoSolicitudAprobacion? estado,
  }) async {
    final query = estado == null ? '' : '?estado=${estado.valorApi}';
    final respuesta = await clienteApi.obtener(
      '/superadmin/solicitudes-conductores$query',
    );
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(SolicitudAprobacion.desdeJson)
        .toList();
  }

  @override
  Future<SolicitudAprobacion> aprobarSolicitud(String solicitudId) async {
    final respuesta = await clienteApi.enviarPost(
      '/superadmin/solicitudes-conductores/$solicitudId/aprobar',
    );
    return SolicitudAprobacion.desdeJson(
      (respuesta['solicitud'] as Map<String, dynamic>?) ?? respuesta,
    );
  }

  @override
  Future<SolicitudAprobacion> rechazarSolicitud({
    required String solicitudId,
    required String motivoRechazo,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/superadmin/solicitudes-conductores/$solicitudId/rechazar',
      cuerpo: {'motivo_rechazo': motivoRechazo.trim()},
    );
    return SolicitudAprobacion.desdeJson(
      (respuesta['solicitud'] as Map<String, dynamic>?) ?? respuesta,
    );
  }

  @override
  Future<List<EmpresaResumen>> listarEmpresas({
    EstadoSuscripcionEmpresa? estado,
  }) async {
    final query = estado == null ? '' : '?estado=${estado.valorApi}';
    final respuesta = await clienteApi.obtener('/superadmin/empresas$query');
    final datos = respuesta['datos'] as List<dynamic>? ?? const [];
    return datos
        .whereType<Map<String, dynamic>>()
        .map(EmpresaResumen.desdeJson)
        .toList();
  }

  @override
  Future<EmpresaResumen> suspenderEmpresa({
    required String empresaId,
    required String motivo,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/superadmin/empresas/$empresaId/suspender',
      cuerpo: {'motivo': motivo.trim()},
    );
    return EmpresaResumen.desdeJson(respuesta);
  }

  @override
  Future<EmpresaResumen> reactivarEmpresa(String empresaId) async {
    final respuesta = await clienteApi.enviarPost(
      '/superadmin/empresas/$empresaId/reactivar',
    );
    return EmpresaResumen.desdeJson(respuesta);
  }
}

/// Adaptador simulado en memoria con solicitudes y empresas realistas para pruebas.
class RepositorioSuperAdminSimulado implements RepositorioSuperAdmin {
  RepositorioSuperAdminSimulado({
    this.retardoSimulado = const Duration(milliseconds: 180),
  }) {
    _sembrar();
  }

  final Duration retardoSimulado;
  final List<SolicitudAprobacion> _solicitudes = [];
  final List<EmpresaResumen> _empresas = [];

  void _sembrar() {
    _solicitudes.addAll([
      SolicitudAprobacion(
        id: 'sol-101',
        usuarioId: 'usr-mateo-rios',
        documentos: const [
          DocumentoCertificado(
            tipo: 'licencia',
            url: 'local://licencia_mateo.jpg',
            hashSha256: 'a1b2c3d4',
            nombreArchivo: 'licencia_mateo.jpg',
          ),
          DocumentoCertificado(
            tipo: 'soat',
            url: 'local://soat_mateo.pdf',
            hashSha256: 'e5f6a7b8',
            nombreArchivo: 'soat_mateo.pdf',
          ),
          DocumentoCertificado(
            tipo: 'tarjeta_propiedad',
            url: 'local://tarjeta_mateo.jpg',
            hashSha256: 'c9d0e1f2',
            nombreArchivo: 'tarjeta_mateo.jpg',
          ),
          DocumentoCertificado(
            tipo: 'antecedentes',
            url: 'local://antecedentes_mateo.pdf',
            hashSha256: '11223344',
            nombreArchivo: 'antecedentes_mateo.pdf',
          ),
          DocumentoCertificado(
            tipo: 'foto',
            url: 'local://foto_mateo.jpg',
            hashSha256: '55667788',
            nombreArchivo: 'foto_mateo.jpg',
          ),
        ],
        estado: EstadoSolicitudAprobacion.pendiente,
        creadaEn: DateTime(2026, 12, 17, 8, 30),
      ),
      SolicitudAprobacion(
        id: 'sol-102',
        usuarioId: 'usr-laura-gomez',
        documentos: const [
          DocumentoCertificado(
            tipo: 'soat',
            url: 'local://soat_vencido.jpg',
            hashSha256: '99887766',
            nombreArchivo: 'soat_vencido.jpg',
          ),
        ],
        estado: EstadoSolicitudAprobacion.rechazada,
        motivoRechazo: 'El SOAT cargado se encuentra vencido.',
        revisadoPor: 'usr-superadmin-01',
        fechaRevision: DateTime(2026, 12, 16, 15, 0),
        creadaEn: DateTime(2026, 12, 16, 10, 0),
      ),
    ]);

    _empresas.addAll(const [
      EmpresaResumen(
        id: 'emp-001',
        razonSocial: 'Transportes del Valle S.A.S.',
        nit: '900123456-7',
        codigoEmpresa: 'BUS-A1B2C3',
        correo: 'admin@transvalle.co',
        telefono: '+573001112233',
        direccion: 'Calle 10 # 20-30, Cali',
        estadoSuscripcion: EstadoSuscripcionEmpresa.activa,
      ),
      EmpresaResumen(
        id: 'emp-002',
        razonSocial: 'Expreso Sabana Ltda.',
        nit: '901987654-3',
        codigoEmpresa: 'BUS-PAGO01',
        correo: 'operaciones@expresosabana.co',
        telefono: '+573104445566',
        direccion: 'Carrera 15 # 45-12, Bogotá',
        estadoSuscripcion: EstadoSuscripcionEmpresa.pendientePago,
      ),
    ]);
  }

  Future<void> _esperar() async {
    if (retardoSimulado > Duration.zero) {
      await Future<void>.delayed(retardoSimulado);
    }
  }

  @override
  Future<List<SolicitudAprobacion>> listarSolicitudesConductores({
    EstadoSolicitudAprobacion? estado,
  }) async {
    await _esperar();
    if (estado == null) return List.unmodifiable(_solicitudes);
    return _solicitudes.where((s) => s.estado == estado).toList();
  }

  @override
  Future<SolicitudAprobacion> aprobarSolicitud(String solicitudId) async {
    await _esperar();
    final indice = _solicitudes.indexWhere((s) => s.id == solicitudId);
    if (indice == -1) {
      throw const ExcepcionApi(
        mensaje: 'No se encontró la solicitud seleccionada.',
        codigoEstado: 404,
      );
    }
    final previa = _solicitudes[indice];
    final actualizada = SolicitudAprobacion(
      id: previa.id,
      usuarioId: previa.usuarioId,
      documentos: previa.documentos,
      estado: EstadoSolicitudAprobacion.aprobada,
      revisadoPor: 'usr-superadmin-01',
      fechaRevision: DateTime.now(),
      creadaEn: previa.creadaEn,
    );
    _solicitudes[indice] = actualizada;
    return actualizada;
  }

  @override
  Future<SolicitudAprobacion> rechazarSolicitud({
    required String solicitudId,
    required String motivoRechazo,
  }) async {
    await _esperar();
    final indice = _solicitudes.indexWhere((s) => s.id == solicitudId);
    if (indice == -1) {
      throw const ExcepcionApi(
        mensaje: 'No se encontró la solicitud seleccionada.',
        codigoEstado: 404,
      );
    }
    final previa = _solicitudes[indice];
    final actualizada = SolicitudAprobacion(
      id: previa.id,
      usuarioId: previa.usuarioId,
      documentos: previa.documentos,
      estado: EstadoSolicitudAprobacion.rechazada,
      motivoRechazo: motivoRechazo.trim(),
      revisadoPor: 'usr-superadmin-01',
      fechaRevision: DateTime.now(),
      creadaEn: previa.creadaEn,
    );
    _solicitudes[indice] = actualizada;
    return actualizada;
  }

  @override
  Future<List<EmpresaResumen>> listarEmpresas({
    EstadoSuscripcionEmpresa? estado,
  }) async {
    await _esperar();
    if (estado == null) return List.unmodifiable(_empresas);
    return _empresas.where((e) => e.estadoSuscripcion == estado).toList();
  }

  @override
  Future<EmpresaResumen> suspenderEmpresa({
    required String empresaId,
    required String motivo,
  }) async {
    await _esperar();
    final indice = _empresas.indexWhere((e) => e.id == empresaId);
    if (indice == -1) {
      throw const ExcepcionApi(
        mensaje: 'No se encontró la empresa seleccionada.',
        codigoEstado: 404,
      );
    }
    final previa = _empresas[indice];
    final actualizada = EmpresaResumen(
      id: previa.id,
      razonSocial: previa.razonSocial,
      nit: previa.nit,
      codigoEmpresa: previa.codigoEmpresa,
      correo: previa.correo,
      telefono: previa.telefono,
      direccion: previa.direccion,
      estadoSuscripcion: EstadoSuscripcionEmpresa.suspendida,
      suscripcionVigenteHasta: previa.suscripcionVigenteHasta,
      motivoSuspension: motivo.trim(),
    );
    _empresas[indice] = actualizada;
    return actualizada;
  }

  @override
  Future<EmpresaResumen> reactivarEmpresa(String empresaId) async {
    await _esperar();
    final indice = _empresas.indexWhere((e) => e.id == empresaId);
    if (indice == -1) {
      throw const ExcepcionApi(
        mensaje: 'No se encontró la empresa seleccionada.',
        codigoEstado: 404,
      );
    }
    final previa = _empresas[indice];
    final actualizada = EmpresaResumen(
      id: previa.id,
      razonSocial: previa.razonSocial,
      nit: previa.nit,
      codigoEmpresa: previa.codigoEmpresa,
      correo: previa.correo,
      telefono: previa.telefono,
      direccion: previa.direccion,
      estadoSuscripcion: EstadoSuscripcionEmpresa.activa,
      suscripcionVigenteHasta: previa.suscripcionVigenteHasta,
    );
    _empresas[indice] = actualizada;
    return actualizada;
  }
}

/// Proveedor del repositorio de SuperAdmin.
final proveedorRepositorioSuperAdmin = Provider<RepositorioSuperAdmin>((ref) {
  if (ConfiguracionEntorno.usarModoSimulado) {
    return RepositorioSuperAdminSimulado();
  }
  return RepositorioSuperAdminHttp(
    clienteApi: ref.watch(proveedorClienteApi),
  );
});
