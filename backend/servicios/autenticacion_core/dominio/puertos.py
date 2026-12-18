"""Puertos hexagonales de salida del microservicio de Autenticación y Core."""

from abc import ABC, abstractmethod
from dataclasses import dataclass
from typing import Any

from compartido.dominio.puertos_almacenamiento import (
    ArchivoAlmacenado,
    PuertoAlmacenamientoArchivos,
)
from servicios.autenticacion_core.dominio.entidades import (
    ConductorBusRegistro,
    Empresa,
    SolicitudAprobacion,
    SuscripcionWompi,
    Usuario,
)

__all__ = [
    "ArchivoAlmacenado",
    "DatosCheckoutWompi",
    "DatosUsuarioOAuth",
    "PuertoAlmacenamientoArchivos",
    "PuertoAlmacenamientoOTPYSesiones",
    "PuertoNotificadorOTP",
    "PuertoPasarelaPago",
    "PuertoProveedorOAuth",
    "PuertoRepositorioConductoresBus",
    "PuertoRepositorioEmpresas",
    "PuertoRepositorioSolicitudesAprobacion",
    "PuertoRepositorioSuscripcionesWompi",
    "PuertoRepositorioUsuarios",
]


@dataclass(frozen=True)
class DatosCheckoutWompi:
    """Información devuelta por la pasarela Wompi para iniciar el pago desde Flutter."""

    referencia_pago: str
    monto_cop: int
    monto_centavos: int
    moneda: str
    llave_publica: str
    firma_integridad: str
    url_checkout: str
    url_redireccion: str


@dataclass(frozen=True)
class DatosUsuarioOAuth:
    """Identidad verificada retornada por un proveedor OAuth (Google o Apple)."""

    proveedor: str  # google | apple
    proveedor_usuario_id: str
    correo: str
    nombre_completo: str


class PuertoRepositorioUsuarios(ABC):
    """Puerto de persistencia para la colección `usuarios`."""

    @abstractmethod
    async def crear(self, usuario: Usuario) -> Usuario:
        """Persiste un nuevo usuario."""

    @abstractmethod
    async def actualizar(self, usuario: Usuario) -> Usuario:
        """Actualiza un usuario existente."""

    @abstractmethod
    async def buscar_por_id(self, usuario_id: str) -> Usuario | None:
        """Busca un usuario por su identificador único."""

    @abstractmethod
    async def buscar_por_correo(self, correo: str) -> Usuario | None:
        """Busca un usuario por su correo electrónico normalizado."""

    @abstractmethod
    async def buscar_por_oauth(self, proveedor: str, proveedor_usuario_id: str) -> Usuario | None:
        """Busca un usuario vinculado a un proveedor OAuth específico."""


class PuertoRepositorioEmpresas(ABC):
    """Puerto de persistencia para la colección `empresas`."""

    @abstractmethod
    async def crear(self, empresa: Empresa) -> Empresa:
        """Persiste una nueva empresa."""

    @abstractmethod
    async def actualizar(self, empresa: Empresa) -> Empresa:
        """Actualiza el estado o datos de una empresa."""

    @abstractmethod
    async def buscar_por_id(self, empresa_id: str) -> Empresa | None:
        """Busca una empresa por su identificador."""

    @abstractmethod
    async def buscar_por_nit(self, nit: str) -> Empresa | None:
        """Busca una empresa por su NIT."""

    @abstractmethod
    async def buscar_por_codigo(self, codigo_empresa: str) -> Empresa | None:
        """Busca una empresa por su código único corporativo."""

    @abstractmethod
    async def listar_todas(self, estado: str | None = None) -> list[Empresa]:
        """Lista empresas registradas con filtro opcional por estado de suscripción."""


class PuertoRepositorioSuscripcionesWompi(ABC):
    """Puerto de persistencia para la colección `suscripciones_wompi`."""

    @abstractmethod
    async def crear(self, suscripcion: SuscripcionWompi) -> SuscripcionWompi:
        """Registra una nueva intención de suscripción Wompi."""

    @abstractmethod
    async def actualizar(self, suscripcion: SuscripcionWompi) -> SuscripcionWompi:
        """Actualiza una suscripción existente."""

    @abstractmethod
    async def buscar_por_referencia(self, referencia_pago: str) -> SuscripcionWompi | None:
        """Busca una suscripción por su referencia única de pago."""

    @abstractmethod
    async def listar_por_empresa(self, empresa_id: str) -> list[SuscripcionWompi]:
        """Lista el historial de suscripciones de una empresa."""


class PuertoRepositorioSolicitudesAprobacion(ABC):
    """Puerto de persistencia para la colección `solicitudes_aprobacion`."""

    @abstractmethod
    async def crear(self, solicitud: SolicitudAprobacion) -> SolicitudAprobacion:
        """Crea una solicitud de aprobación documental."""

    @abstractmethod
    async def actualizar(self, solicitud: SolicitudAprobacion) -> SolicitudAprobacion:
        """Actualiza el estado y auditoría de una solicitud."""

    @abstractmethod
    async def buscar_por_id(self, solicitud_id: str) -> SolicitudAprobacion | None:
        """Obtiene una solicitud por su ID."""

    @abstractmethod
    async def buscar_ultima_por_usuario(self, usuario_id: str) -> SolicitudAprobacion | None:
        """Obtiene la solicitud más reciente de un usuario."""

    @abstractmethod
    async def listar(self, estado: str | None = None) -> list[SolicitudAprobacion]:
        """Lista solicitudes con filtro opcional por estado."""


class PuertoRepositorioConductoresBus(ABC):
    """Puerto de acceso a conductores de bus registrados por las empresas (`conductores_bus`)."""

    @abstractmethod
    async def buscar_por_empresa_y_cedula(
        self,
        empresa_id: str,
        cedula: str,
    ) -> ConductorBusRegistro | None:
        """Busca un conductor de bus por `empresa_id` y `cedula`."""

    @abstractmethod
    async def crear(self, conductor: ConductorBusRegistro) -> ConductorBusRegistro:
        """Registra un conductor de bus (usado para vinculación inicial y pruebas)."""


class PuertoPasarelaPago(ABC):
    """Puerto hexagonal para la pasarela de pagos Wompi (Colombia, COP)."""

    @abstractmethod
    async def crear_transaccion_checkout(
        self,
        referencia_pago: str,
        monto_cop: int,
        correo_cliente: str,
    ) -> DatosCheckoutWompi:
        """Prepara los parámetros firmados y URL de checkout para pago en Wompi."""

    async def consultar_transaccion(self, id_transaccion: str) -> dict[str, Any]:
        raise NotImplementedError

    @abstractmethod
    def validar_firma_webhook(
        self,
        payload: dict[str, Any],
        encabezado_checksum: str | None = None,
    ) -> bool:
        """Valida la firma criptográfica HMAC/SHA-256 de un evento webhook de Wompi."""


class PuertoNotificadorOTP(ABC):
    """Puerto de salida para envío de códigos OTP (correo electrónico / SMS)."""

    @abstractmethod
    async def enviar_codigo_otp(
        self,
        destino_correo: str,
        codigo: str,
        ttl_segundos: int,
    ) -> None:
        """Envía el código OTP al correo del usuario."""


class PuertoAlmacenamientoOTPYSesiones(ABC):
    """Puerto para almacenamiento temporal de códigos OTP con TTL y revocación de sesiones."""

    @abstractmethod
    async def guardar_otp(self, correo: str, codigo: str, ttl_segundos: int) -> None:
        """Guarda un código OTP con expiración automática."""

    async def emitir_otp(
        self, correo: str, codigo: str, ttl: int, notificador: PuertoNotificadorOTP
    ) -> None:
        await notificador.enviar_codigo_otp(correo, codigo, ttl)
        await self.guardar_otp(correo, codigo, ttl)

    @abstractmethod
    async def verificar_y_consumir_otp(self, correo: str, codigo: str) -> bool:
        """Verifica que el OTP coincida y lo consume para evitar reutilización."""

    @abstractmethod
    async def revocar_token(self, jti: str, ttl_segundos: int) -> None:
        """Registra un JTI revocado hasta su expiración."""

    @abstractmethod
    async def esta_token_revocado(self, jti: str) -> bool:
        """Indica si un token JWT fue revocado explícitamente."""


class PuertoProveedorOAuth(ABC):
    """Puerto hexagonal para verificación de tokens OAuth de Google y Apple."""

    @abstractmethod
    async def verificar_token_id(self, proveedor: str, token_id: str) -> DatosUsuarioOAuth:
        """Valida el token emitido por Google o Apple y retorna la identidad verificada."""
