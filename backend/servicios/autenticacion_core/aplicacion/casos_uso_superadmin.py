"""Casos de uso de SuperAdmin: aprobación de Conductores Particulares y control de Empresas."""

from dataclasses import dataclass

from compartido.dominio.excepciones import (
    ErrorConflicto,
    ErrorNoEncontrado,
    ErrorValidacion,
)
from compartido.dominio.puertos_almacenamiento import PuertoAlmacenamientoArchivos
from compartido.dominio.roles import EstadoSolicitudAprobacion
from servicios.autenticacion_core.dominio.entidades import (
    DocumentoCertificado,
    Empresa,
    SolicitudAprobacion,
    Usuario,
)
from servicios.autenticacion_core.dominio.puertos import (
    PuertoRepositorioEmpresas,
    PuertoRepositorioSolicitudesAprobacion,
    PuertoRepositorioUsuarios,
)

TIPOS_DOCUMENTOS_REQUERIDOS = {
    "licencia",
    "soat",
    "tarjeta_propiedad",
    "antecedentes",
    "foto",
}


@dataclass(frozen=True)
class ArchivoCertificadoEntrada:
    """Archivo binario de certificado enviado por un aspirante a Conductor Particular."""

    tipo: str
    nombre_archivo: str
    tipo_contenido: str
    contenido: bytes


class EnviarSolicitudConductorParticular:
    """Recibe y almacena certificados de un usuario Pasajero para solicitar rol Conductor Particular."""

    def __init__(
        self,
        repo_usuarios: PuertoRepositorioUsuarios,
        repo_solicitudes: PuertoRepositorioSolicitudesAprobacion,
        almacenamiento_archivos: PuertoAlmacenamientoArchivos,
    ) -> None:
        self._repo_usuarios = repo_usuarios
        self._repo_solicitudes = repo_solicitudes
        self._almacenamiento = almacenamiento_archivos

    async def ejecutar(
        self,
        usuario_id: str,
        archivos: list[ArchivoCertificadoEntrada],
    ) -> SolicitudAprobacion:
        usuario = await self._repo_usuarios.buscar_por_id(usuario_id)
        if usuario is None:
            raise ErrorNoEncontrado("Usuario no encontrado.", codigo="USUARIO_NO_ENCONTRADO")

        tipos_recibidos = {a.tipo.strip().lower() for a in archivos}
        faltantes = TIPOS_DOCUMENTOS_REQUERIDOS - tipos_recibidos
        if faltantes:
            raise ErrorValidacion(
                "Faltan certificados obligatorios para la solicitud: "
                + ", ".join(sorted(faltantes)),
                codigo="CERTIFICADOS_INCOMPLETOS",
            )

        ultima = await self._repo_solicitudes.buscar_ultima_por_usuario(usuario.id)
        if ultima is not None and ultima.estado == EstadoSolicitudAprobacion.PENDIENTE:
            raise ErrorConflicto(
                "Ya existe una solicitud pendiente de revisión por SuperAdmin.",
                codigo="SOLICITUD_PENDIENTE_EXISTENTE",
            )

        documentos_guardados: list[DocumentoCertificado] = []
        for archivo in archivos:
            tipo_limpio = archivo.tipo.strip().lower()
            almacenado = await self._almacenamiento.guardar_archivo(
                contenido=archivo.contenido,
                nombre_archivo=archivo.nombre_archivo,
                carpeta=f"certificados/{usuario.id}/{tipo_limpio}",
                tipo_contenido=archivo.tipo_contenido,
            )
            documentos_guardados.append(
                DocumentoCertificado(
                    tipo=tipo_limpio,
                    url=almacenado.url,
                    clave=almacenado.clave,
                    hash_sha256=almacenado.hash_sha256,
                    nombre_archivo=archivo.nombre_archivo,
                )
            )

        solicitud = SolicitudAprobacion(
            usuario_id=usuario.id,
            documentos=documentos_guardados,
            estado=EstadoSolicitudAprobacion.PENDIENTE,
        )
        solicitud = await self._repo_solicitudes.crear(solicitud)

        usuario.marcar_solicitud_particular_pendiente()
        await self._repo_usuarios.actualizar(usuario)
        return solicitud


class ListarSolicitudesAprobacion:
    """Lista las solicitudes de Conductores Particulares para revisión de SuperAdmin."""

    def __init__(self, repo_solicitudes: PuertoRepositorioSolicitudesAprobacion) -> None:
        self._repo_solicitudes = repo_solicitudes

    async def ejecutar(self, estado: str | None = None) -> list[SolicitudAprobacion]:
        return await self._repo_solicitudes.listar(estado=estado)


class AprobarConductorParticular:
    """Aprueba una solicitud de Conductor Particular habilitando la alternancia de perfil."""

    def __init__(
        self,
        repo_solicitudes: PuertoRepositorioSolicitudesAprobacion,
        repo_usuarios: PuertoRepositorioUsuarios,
    ) -> None:
        self._repo_solicitudes = repo_solicitudes
        self._repo_usuarios = repo_usuarios

    async def ejecutar(
        self,
        solicitud_id: str,
        superadmin_id: str,
    ) -> tuple[SolicitudAprobacion, Usuario]:
        solicitud = await self._repo_solicitudes.buscar_por_id(solicitud_id)
        if solicitud is None:
            raise ErrorNoEncontrado(
                "Solicitud de aprobación no encontrada.",
                codigo="SOLICITUD_NO_ENCONTRADA",
            )

        usuario = await self._repo_usuarios.buscar_por_id(solicitud.usuario_id)
        if usuario is None:
            raise ErrorNoEncontrado("Usuario solicitante no encontrado.", codigo="USUARIO_NO_ENCONTRADO")

        solicitud.aprobar(superadmin_id)
        usuario.aprobar_conductor_particular()

        solicitud = await self._repo_solicitudes.actualizar(solicitud)
        usuario = await self._repo_usuarios.actualizar(usuario)
        return solicitud, usuario


class RechazarConductorParticular:
    """Rechaza una solicitud de Conductor Particular registrando el motivo obligatorio."""

    def __init__(
        self,
        repo_solicitudes: PuertoRepositorioSolicitudesAprobacion,
        repo_usuarios: PuertoRepositorioUsuarios,
    ) -> None:
        self._repo_solicitudes = repo_solicitudes
        self._repo_usuarios = repo_usuarios

    async def ejecutar(
        self,
        solicitud_id: str,
        superadmin_id: str,
        motivo_rechazo: str,
    ) -> tuple[SolicitudAprobacion, Usuario]:
        solicitud = await self._repo_solicitudes.buscar_por_id(solicitud_id)
        if solicitud is None:
            raise ErrorNoEncontrado(
                "Solicitud de aprobación no encontrada.",
                codigo="SOLICITUD_NO_ENCONTRADA",
            )

        usuario = await self._repo_usuarios.buscar_por_id(solicitud.usuario_id)
        if usuario is None:
            raise ErrorNoEncontrado("Usuario solicitante no encontrado.", codigo="USUARIO_NO_ENCONTRADO")

        solicitud.rechazar(superadmin_id, motivo_rechazo)
        usuario.rechazar_conductor_particular()

        solicitud = await self._repo_solicitudes.actualizar(solicitud)
        usuario = await self._repo_usuarios.actualizar(usuario)
        return solicitud, usuario


class ListarEmpresasSuperAdmin:
    """Lista las empresas de bus registradas y su estado de suscripción Wompi."""

    def __init__(self, repo_empresas: PuertoRepositorioEmpresas) -> None:
        self._repo_empresas = repo_empresas

    async def ejecutar(self, estado: str | None = None) -> list[Empresa]:
        return await self._repo_empresas.listar_todas(estado=estado)


class SuspenderEmpresa:
    """Suspende una empresa bloqueando acceso a su dashboard y a sus conductores."""

    def __init__(self, repo_empresas: PuertoRepositorioEmpresas) -> None:
        self._repo_empresas = repo_empresas

    async def ejecutar(self, empresa_id: str, motivo: str) -> Empresa:
        empresa = await self._repo_empresas.buscar_por_id(empresa_id)
        if empresa is None:
            raise ErrorNoEncontrado("Empresa no encontrada.", codigo="EMPRESA_NO_ENCONTRADA")

        empresa.suspender(motivo)
        return await self._repo_empresas.actualizar(empresa)


class ReactivarEmpresa:
    """Reactiva una empresa previamente suspendida por SuperAdmin."""

    def __init__(self, repo_empresas: PuertoRepositorioEmpresas) -> None:
        self._repo_empresas = repo_empresas

    async def ejecutar(self, empresa_id: str) -> Empresa:
        empresa = await self._repo_empresas.buscar_por_id(empresa_id)
        if empresa is None:
            raise ErrorNoEncontrado("Empresa no encontrada.", codigo="EMPRESA_NO_ENCONTRADA")

        empresa.reactivar()
        return await self._repo_empresas.actualizar(empresa)
