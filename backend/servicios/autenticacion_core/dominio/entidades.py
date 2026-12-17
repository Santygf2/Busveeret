"""Entidades y objetos de valor del dominio de Autenticación, Empresas (Wompi) y SuperAdmin."""

from dataclasses import dataclass, field
from datetime import UTC, datetime
from typing import Any
import uuid

from compartido.dominio.excepciones import ErrorAutorizacion, ErrorValidacion
from compartido.dominio.roles import (
    EstadoConductorParticular,
    EstadoSolicitudAprobacion,
    EstadoSuscripcionEmpresa,
    RolUsuario,
)


def ahora_utc() -> datetime:
    """Retorna la fecha y hora actual en UTC."""
    return datetime.now(UTC)


def nuevo_id() -> str:
    """Genera un identificador único en formato UUID4."""
    return str(uuid.uuid4())


@dataclass
class DocumentoCertificado:
    """Objeto de valor que representa un certificado cargado por un aspirante a Conductor Particular."""

    tipo: str  # licencia | soat | tarjeta_propiedad | antecedentes | foto
    url: str
    clave: str
    hash_sha256: str
    nombre_archivo: str


@dataclass
class Usuario:
    """Entidad de cuenta de usuario multi-rol en Busveeret."""

    correo: str
    nombre_completo: str
    hash_contrasena: str | None = None
    roles_habilitados: list[RolUsuario] = field(default_factory=lambda: [RolUsuario.PASAJERO])
    rol_activo: RolUsuario = RolUsuario.PASAJERO
    estado_conductor_particular: EstadoConductorParticular = EstadoConductorParticular.NO_SOLICITADO
    empresa_id: str | None = None
    oauth_proveedores: dict[str, str] = field(default_factory=dict)
    activo: bool = True
    id: str = field(default_factory=nuevo_id)
    creado_en: datetime = field(default_factory=ahora_utc)
    actualizado_en: datetime = field(default_factory=ahora_utc)

    def alternar_rol_activo(self, rol_destino: RolUsuario) -> None:
        """Alterna entre Pasajero y Conductor Particular validando la aprobación de SuperAdmin."""
        if rol_destino not in (RolUsuario.PASAJERO, RolUsuario.CONDUCTOR_PARTICULAR):
            raise ErrorValidacion(
                "Solo se permite alternar entre los perfiles 'pasajero' y 'conductor_particular'.",
                codigo="ROL_ALTERNANCIA_INVALIDO",
            )

        if rol_destino == RolUsuario.CONDUCTOR_PARTICULAR:
            if self.estado_conductor_particular != EstadoConductorParticular.APROBADO:
                raise ErrorAutorizacion(
                    "Tu perfil de Conductor Particular aún no está aprobado por SuperAdmin. "
                    f"Estado actual: {self.estado_conductor_particular.value}.",
                    codigo="CONDUCTOR_PARTICULAR_NO_APROBADO",
                )
            if RolUsuario.CONDUCTOR_PARTICULAR not in self.roles_habilitados:
                self.roles_habilitados.append(RolUsuario.CONDUCTOR_PARTICULAR)

        if rol_destino not in self.roles_habilitados:
            raise ErrorAutorizacion(
                f"El usuario no tiene habilitado el rol '{rol_destino.value}'.",
                codigo="ROL_NO_HABILITADO",
            )

        self.rol_activo = rol_destino
        self.actualizado_en = ahora_utc()

    def marcar_solicitud_particular_pendiente(self) -> None:
        """Marca el perfil de conductor particular como pendiente de revisión."""
        self.estado_conductor_particular = EstadoConductorParticular.PENDIENTE
        self.actualizado_en = ahora_utc()

    def aprobar_conductor_particular(self) -> None:
        """Habilita al usuario como Conductor Particular tras aprobación de SuperAdmin."""
        self.estado_conductor_particular = EstadoConductorParticular.APROBADO
        if RolUsuario.CONDUCTOR_PARTICULAR not in self.roles_habilitados:
            self.roles_habilitados.append(RolUsuario.CONDUCTOR_PARTICULAR)
        self.actualizado_en = ahora_utc()

    def rechazar_conductor_particular(self) -> None:
        """Marca como rechazado el perfil de conductor particular y revierte rol activo a pasajero si aplica."""
        self.estado_conductor_particular = EstadoConductorParticular.RECHAZADO
        if self.rol_activo == RolUsuario.CONDUCTOR_PARTICULAR:
            self.rol_activo = RolUsuario.PASAJERO
        if RolUsuario.CONDUCTOR_PARTICULAR in self.roles_habilitados:
            self.roles_habilitados.remove(RolUsuario.CONDUCTOR_PARTICULAR)
        self.actualizado_en = ahora_utc()


@dataclass
class Empresa:
    """Entidad de empresa de transporte público registrada en Busveeret."""

    razon_social: str
    nit: str
    codigo_empresa: str
    correo: str
    telefono: str
    direccion: str
    estado_suscripcion: EstadoSuscripcionEmpresa = EstadoSuscripcionEmpresa.PENDIENTE_PAGO
    suscripcion_vigente_hasta: datetime | None = None
    motivo_suspension: str | None = None
    id: str = field(default_factory=nuevo_id)
    creada_en: datetime = field(default_factory=ahora_utc)
    actualizada_en: datetime = field(default_factory=ahora_utc)

    def tiene_suscripcion_operativa(self, momento: datetime | None = None) -> bool:
        """Indica si la empresa está activa y con suscripción vigente."""
        ahora = momento or ahora_utc()
        if self.estado_suscripcion != EstadoSuscripcionEmpresa.ACTIVA:
            return False
        if self.suscripcion_vigente_hasta is None:
            return True
        vigente = self.suscripcion_vigente_hasta
        if vigente.tzinfo is None:
            vigente = vigente.replace(tzinfo=UTC)
        return vigente >= ahora

    def activar_suscripcion(self, vigente_hasta: datetime) -> None:
        """Activa la suscripción de la empresa hasta la fecha indicada."""
        self.estado_suscripcion = EstadoSuscripcionEmpresa.ACTIVA
        self.suscripcion_vigente_hasta = vigente_hasta
        self.motivo_suspension = None
        self.actualizada_en = ahora_utc()

    def suspender(self, motivo: str) -> None:
        """Suspende manualmente la empresa bloqueando dashboard y conductores."""
        motivo_limpio = motivo.strip()
        if not motivo_limpio:
            raise ErrorValidacion(
                "Debe indicar una justificación obligatoria para suspender la empresa.",
                codigo="MOTIVO_SUSPENSION_REQUERIDO",
            )
        self.estado_suscripcion = EstadoSuscripcionEmpresa.SUSPENDIDA
        self.motivo_suspension = motivo_limpio
        self.actualizada_en = ahora_utc()

    def reactivar(self, momento: datetime | None = None) -> None:
        """Reactiva una empresa suspendida restaurando su estado según vigencia de suscripción."""
        ahora = momento or ahora_utc()
        self.motivo_suspension = None
        if self.suscripcion_vigente_hasta is not None:
            vigente = self.suscripcion_vigente_hasta
            if vigente.tzinfo is None:
                vigente = vigente.replace(tzinfo=UTC)
            if vigente >= ahora:
                self.estado_suscripcion = EstadoSuscripcionEmpresa.ACTIVA
            else:
                self.estado_suscripcion = EstadoSuscripcionEmpresa.VENCIDA
        else:
            self.estado_suscripcion = EstadoSuscripcionEmpresa.PENDIENTE_PAGO
        self.actualizada_en = ahora_utc()


@dataclass
class SuscripcionWompi:
    """Entidad que registra una transacción/suscripción empresarial procesada con Wompi (COP)."""

    empresa_id: str
    referencia_pago: str
    monto_cop: int
    estado: str = "pendiente"  # pendiente | aprobada | rechazada | anulada | error
    transaccion_wompi_id: str | None = None
    url_checkout: str | None = None
    vigente_hasta: datetime | None = None
    payload_webhook: dict[str, Any] | None = None
    intentos_auditoria: list[dict[str, Any]] = field(default_factory=list)
    id: str = field(default_factory=nuevo_id)
    creada_en: datetime = field(default_factory=ahora_utc)
    actualizada_en: datetime = field(default_factory=ahora_utc)

    def registrar_auditoria(self, evento: str, detalle: str, payload: dict[str, Any] | None = None) -> None:
        """Añade una entrada de auditoría para trazabilidad de webhooks y rechazos."""
        self.intentos_auditoria.append(
            {
                "fecha": ahora_utc().isoformat(),
                "evento": evento,
                "detalle": detalle,
                "payload": payload,
            }
        )
        self.actualizada_en = ahora_utc()


@dataclass
class SolicitudAprobacion:
    """Entidad de solicitud documental de un aspirante a Conductor Particular."""

    usuario_id: str
    documentos: list[DocumentoCertificado]
    estado: EstadoSolicitudAprobacion = EstadoSolicitudAprobacion.PENDIENTE
    motivo_rechazo: str | None = None
    revisado_por: str | None = None
    fecha_revision: datetime | None = None
    id: str = field(default_factory=nuevo_id)
    creada_en: datetime = field(default_factory=ahora_utc)
    actualizada_en: datetime = field(default_factory=ahora_utc)

    def aprobar(self, superadmin_id: str) -> None:
        """Aprueba la solicitud dejando auditoría del revisor y fecha."""
        if self.estado != EstadoSolicitudAprobacion.PENDIENTE:
            raise ErrorValidacion(
                f"Solo se pueden aprobar solicitudes en estado 'pendiente' (actual: '{self.estado.value}').",
                codigo="SOLICITUD_NO_PENDIENTE",
            )
        ahora = ahora_utc()
        self.estado = EstadoSolicitudAprobacion.APROBADA
        self.motivo_rechazo = None
        self.revisado_por = superadmin_id
        self.fecha_revision = ahora
        self.actualizada_en = ahora

    def rechazar(self, superadmin_id: str, motivo: str) -> None:
        """Rechaza la solicitud exigiendo un motivo obligatorio."""
        if self.estado != EstadoSolicitudAprobacion.PENDIENTE:
            raise ErrorValidacion(
                f"Solo se pueden rechazar solicitudes en estado 'pendiente' (actual: '{self.estado.value}').",
                codigo="SOLICITUD_NO_PENDIENTE",
            )
        motivo_limpio = motivo.strip()
        if not motivo_limpio:
            raise ErrorValidacion(
                "Debe proporcionar un motivo obligatorio al rechazar la solicitud.",
                codigo="MOTIVO_RECHAZO_REQUERIDO",
            )
        ahora = ahora_utc()
        self.estado = EstadoSolicitudAprobacion.RECHAZADA
        self.motivo_rechazo = motivo_limpio
        self.revisado_por = superadmin_id
        self.fecha_revision = ahora
        self.actualizada_en = ahora


@dataclass
class ConductorBusRegistro:
    """Proyección mínima de un conductor de bus registrado en la colección `conductores_bus`."""

    empresa_id: str
    cedula: str
    nombre: str
    activo: bool = True
    id: str = field(default_factory=nuevo_id)
