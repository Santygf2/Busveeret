"""Esquemas Pydantic (contratos HTTP/OpenAPI) en español para el Módulo 01."""

from datetime import datetime
from typing import Any

from pydantic import BaseModel, EmailStr, Field

from compartido.dominio.roles import (
    EstadoConductorParticular,
    EstadoSolicitudAprobacion,
    EstadoSuscripcionEmpresa,
    RolUsuario,
)


# === Respuestas comunes ===


class TokensRespuesta(BaseModel):
    """Par de tokens JWT para autenticación en la app Flutter."""

    token_acceso: str = Field(..., description="JWT de acceso (enviar en header Authorization: Bearer <token>).")
    token_refresco: str = Field(..., description="JWT de refresco para renovar la sesión.")
    tipo_token: str = Field(default="bearer", description="Esquema de autenticación.")
    expira_en_segundos: int = Field(..., description="Tiempo de vida del token de acceso en segundos.")


class UsuarioRespuesta(BaseModel):
    """Información del usuario autenticado y sus roles habilitados."""

    id: str
    correo: EmailStr
    nombre_completo: str
    roles_habilitados: list[RolUsuario]
    rol_activo: RolUsuario
    estado_conductor_particular: EstadoConductorParticular
    empresa_id: str | None = None
    activo: bool


class SesionUsuarioRespuesta(BaseModel):
    """Respuesta unificada de registro, login y alternancia de perfil."""

    usuario: UsuarioRespuesta
    tokens: TokensRespuesta


class SesionConductorBusRespuesta(BaseModel):
    """Respuesta de inicio de sesión simplificado para Conductor de Bus."""

    conductor_id: str
    nombre: str
    cedula: str
    empresa_id: str
    codigo_empresa: str
    rol_activo: RolUsuario = RolUsuario.CONDUCTOR_BUS
    tokens: TokensRespuesta


# === Solicitudes de Autenticación ===


class SolicitarOTPPeticion(BaseModel):
    """Solicitud de envío de código OTP de verificación."""

    correo: EmailStr = Field(..., examples=["pasajero@busveeret.co"])


class SolicitarOTPRespuesta(BaseModel):
    """Confirmación de envío de código OTP."""

    mensaje: str
    expira_en_segundos: int


class RegistrarUsuarioPeticion(BaseModel):
    """Registro de cuenta general (perfil base Pasajero)."""

    correo: EmailStr = Field(..., examples=["camila@busveeret.co"])
    contrasena: str = Field(..., min_length=8, examples=["ClaveSegura2026!"])
    nombre_completo: str = Field(..., min_length=2, max_length=120, examples=["Camila Pérez"])
    codigo_otp: str = Field(..., min_length=4, max_length=10, examples=["123456"])


class IniciarSesionCorreoPeticion(BaseModel):
    """Inicio de sesión con correo y contraseña (OTP obligatorio para cuentas `admin_empresa`)."""

    correo: EmailStr = Field(..., examples=["camila@busveeret.co"])
    contrasena: str = Field(..., min_length=1, examples=["ClaveSegura2026!"])
    codigo_otp: str | None = Field(
        default=None,
        description="Código OTP (obligatorio para administradores de empresa de bus).",
        examples=["123456"],
    )


class IniciarSesionOAuthPeticion(BaseModel):
    """Inicio de sesión o vinculación con proveedor OAuth (Google o Apple)."""

    proveedor: str = Field(..., description="Proveedor OAuth: 'google' o 'apple'.", examples=["google"])
    token_id: str = Field(..., description="Token ID emitido por Google o Apple.")


class IniciarSesionConductorBusPeticion(BaseModel):
    """Acceso simplificado de Conductor de Bus (solo cédula y código único de empresa)."""

    cedula: str = Field(..., min_length=4, max_length=30, examples=["1020304050"])
    codigo_empresa: str = Field(..., min_length=4, max_length=20, examples=["BUS-A1B2C3"])


class AlternarPerfilPeticion(BaseModel):
    """Cambio de dashboard activo entre Pasajero y Conductor Particular sin cerrar sesión."""

    rol_destino: RolUsuario = Field(
        ...,
        description="Rol destino: 'pasajero' o 'conductor_particular'.",
        examples=["conductor_particular"],
    )


class RefrescarTokenPeticion(BaseModel):
    """Renovación de par de tokens JWT."""

    token_refresco: str


class MensajeRespuesta(BaseModel):
    """Respuesta simple con mensaje informativo."""

    mensaje: str


# === Empresas y Wompi ===


class RegistrarEmpresaPeticion(BaseModel):
    """Formulario de registro de Empresa de Bus."""

    razon_social: str = Field(..., min_length=2, max_length=160, examples=["Transportes del Valle S.A.S."])
    nit: str = Field(..., min_length=5, max_length=30, examples=["900123456-7"])
    correo_corporativo: EmailStr = Field(..., examples=["admin@transvalle.co"])
    contrasena: str = Field(..., min_length=8, examples=["EmpresaSegura2026!"])
    telefono: str = Field(..., min_length=7, max_length=25, examples=["+573001112233"])
    direccion: str = Field(..., min_length=4, max_length=200, examples=["Calle 10 # 20-30, Cali"])


class EmpresaRespuesta(BaseModel):
    """Representación pública/administrativa de una empresa de bus."""

    id: str
    razon_social: str
    nit: str
    codigo_empresa: str
    correo: EmailStr
    telefono: str
    direccion: str
    estado_suscripcion: EstadoSuscripcionEmpresa
    suscripcion_vigente_hasta: datetime | None = None
    motivo_suspension: str | None = None


class RegistrarEmpresaRespuesta(BaseModel):
    """Respuesta al registrar una empresa: datos empresariales, usuario admin y tokens."""

    empresa: EmpresaRespuesta
    usuario_admin: UsuarioRespuesta
    tokens: TokensRespuesta


class IniciarCheckoutWompiPeticion(BaseModel):
    """Parámetros opcionales para iniciar el checkout de suscripción Wompi en COP."""

    monto_cop: int | None = Field(
        default=None,
        gt=0,
        description="Monto en pesos colombianos (COP). Si se omite, usa la tarifa configurada.",
        examples=[150000],
    )


class CheckoutWompiRespuesta(BaseModel):
    """Datos firmados para abrir el checkout de Wompi desde Flutter."""

    suscripcion_id: str
    referencia_pago: str
    monto_cop: int
    monto_centavos: int
    moneda: str
    llave_publica: str
    firma_integridad: str
    url_checkout: str
    url_redireccion: str
    estado: str


class SuscripcionResumenRespuesta(BaseModel):
    """Resumen de una suscripción Wompi."""

    id: str
    referencia_pago: str
    transaccion_wompi_id: str | None = None
    monto_cop: int
    estado: str
    vigente_hasta: datetime | None = None
    creada_en: datetime


class EstadoEmpresaDetalleRespuesta(BaseModel):
    """Detalle operativo de la empresa y su historial de suscripciones Wompi."""

    empresa: EmpresaRespuesta
    suscripciones: list[SuscripcionResumenRespuesta]


class WebhookWompiRespuesta(BaseModel):
    """Confirmación de recepción y procesamiento de webhook Wompi."""

    referencia_pago: str
    estado_suscripcion: str
    estado_empresa: str
    idempotente: bool


# === SuperAdmin y Solicitudes de Aprobación ===


class DocumentoCertificadoRespuesta(BaseModel):
    """Metadatos de un certificado cargado por un aspirante a Conductor Particular."""

    tipo: str
    url: str
    hash_sha256: str
    nombre_archivo: str


class SolicitudAprobacionRespuesta(BaseModel):
    """Solicitud de aprobación de Conductor Particular."""

    id: str
    usuario_id: str
    documentos: list[DocumentoCertificadoRespuesta]
    estado: EstadoSolicitudAprobacion
    motivo_rechazo: str | None = None
    revisado_por: str | None = None
    fecha_revision: datetime | None = None
    creada_en: datetime


class RechazarSolicitudPeticion(BaseModel):
    """Motivo obligatorio al rechazar certificados de Conductor Particular."""

    motivo_rechazo: str = Field(
        ...,
        min_length=5,
        max_length=500,
        examples=["El SOAT cargado se encuentra vencido. Por favor suba uno vigente."],
    )


class SuspenderEmpresaPeticion(BaseModel):
    """Justificación obligatoria para suspender una empresa de bus."""

    motivo: str = Field(
        ...,
        min_length=5,
        max_length=500,
        examples=["Incumplimiento de términos de servicio y documentación vencida."],
    )


class DecisionSolicitudRespuesta(BaseModel):
    """Resultado de aprobar o rechazar una solicitud de Conductor Particular."""

    solicitud: SolicitudAprobacionRespuesta
    usuario: UsuarioRespuesta


class SaludRespuesta(BaseModel):
    """Respuesta de estado de salud del microservicio."""

    servicio: str
    estado: str
    detalles: dict[str, Any] = Field(default_factory=dict)
