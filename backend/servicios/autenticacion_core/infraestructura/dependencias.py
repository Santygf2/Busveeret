"""Contenedor de dependencias y middlewares de autorización por rol para FastAPI."""

from collections.abc import Callable
from typing import Any

from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from compartido.configuracion import Configuracion, obtener_configuracion
from compartido.dominio.excepciones import ErrorAutenticacion, ErrorAutorizacion
from compartido.dominio.puertos_almacenamiento import PuertoAlmacenamientoArchivos
from compartido.dominio.roles import EstadoSuscripcionEmpresa, RolUsuario
from compartido.infraestructura.almacenamiento_local import AdaptadorAlmacenamientoLocal
from compartido.infraestructura.persistencia import BaseDatosMemoria, BaseDatosPostgres
from compartido.infraestructura.redis_cliente import ConexionRedis
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT, GestorJWT
from servicios.autenticacion_core.dominio.puertos import (
    PuertoAlmacenamientoOTPYSesiones,
    PuertoNotificadorOTP,
    PuertoPasarelaPago,
    PuertoProveedorOAuth,
    PuertoRepositorioConductoresBus,
    PuertoRepositorioEmpresas,
    PuertoRepositorioSolicitudesAprobacion,
    PuertoRepositorioSuscripcionesWompi,
    PuertoRepositorioUsuarios,
)
from servicios.autenticacion_core.infraestructura.adaptador_oauth import (
    AdaptadorProveedorOAuth,
)
from servicios.autenticacion_core.infraestructura.adaptador_redis import (
    AdaptadorRedisOTPYSesiones,
    NotificadorOTPLocal,
)
from servicios.autenticacion_core.infraestructura.adaptador_wompi import (
    AdaptadorPasarelaWompi,
)
from servicios.autenticacion_core.infraestructura.notificador_smtp import NotificadorOTPSMTP
from servicios.autenticacion_core.infraestructura.repositorios_postgres import (
    RepositorioConductoresBusPostgres,
    RepositorioEmpresasPostgres,
    RepositorioSolicitudesAprobacionPostgres,
    RepositorioSuscripcionesWompiPostgres,
    RepositorioUsuariosPostgres,
)

esquema_bearer = HTTPBearer(auto_error=False)


class ContenedorCore:
    """Agrupa las instancias de infraestructura y adaptadores del microservicio."""

    def __init__(
        self,
        configuracion: Configuracion | None = None,
        base_datos_externa: Any = None,
        cliente_redis_externo: Any = None,
        almacenamiento_externo: PuertoAlmacenamientoArchivos | None = None,
    ) -> None:
        self.configuracion = configuracion or obtener_configuracion()
        if base_datos_externa is not None:
            self.base_datos = base_datos_externa
        elif self.configuracion.modo_memoria:
            self.base_datos = BaseDatosMemoria()
        else:
            self.base_datos = BaseDatosPostgres(self.configuracion.database_url)

        self.redis = ConexionRedis(url=self.configuracion.redis_url)
        if cliente_redis_externo is not None:
            self.redis.usar_cliente_externo(cliente_redis_externo)
        elif self.configuracion.modo_memoria:
            import fakeredis.aioredis

            self.redis.usar_cliente_externo(
                fakeredis.aioredis.FakeRedis(decode_responses=True)
            )

        self.gestor_jwt = GestorJWT(self.configuracion)
        self.notificador_otp: PuertoNotificadorOTP = (
            NotificadorOTPSMTP(self.configuracion)
            if self.configuracion.otp_modo_entrega == "smtp"
            else NotificadorOTPLocal()
        )
        self.pasarela_pago: PuertoPasarelaPago = AdaptadorPasarelaWompi(self.configuracion)
        self.proveedor_oauth: PuertoProveedorOAuth = AdaptadorProveedorOAuth(self.configuracion)
        self.almacenamiento_archivos: PuertoAlmacenamientoArchivos = (
            almacenamiento_externo
            or AdaptadorAlmacenamientoLocal(
                directorio_base=self.configuracion.almacenamiento_directorio_local,
                url_base=self.configuracion.almacenamiento_url_base,
            )
        )

    @property
    def repo_usuarios(self) -> PuertoRepositorioUsuarios:
        return RepositorioUsuariosPostgres(self.base_datos)

    @property
    def repo_empresas(self) -> PuertoRepositorioEmpresas:
        return RepositorioEmpresasPostgres(self.base_datos)

    @property
    def repo_suscripciones(self) -> PuertoRepositorioSuscripcionesWompi:
        return RepositorioSuscripcionesWompiPostgres(self.base_datos)

    @property
    def repo_solicitudes(self) -> PuertoRepositorioSolicitudesAprobacion:
        return RepositorioSolicitudesAprobacionPostgres(self.base_datos)

    @property
    def repo_conductores_bus(self) -> PuertoRepositorioConductoresBus:
        return RepositorioConductoresBusPostgres(self.base_datos)

    @property
    def almacen_otp_sesiones(self) -> PuertoAlmacenamientoOTPYSesiones:
        return AdaptadorRedisOTPYSesiones(
            self.redis.cliente, self.configuracion.otp_reenvio_segundos,
            self.configuracion.otp_intentos_maximos,
        )


def obtener_contenedor(request: Request) -> ContenedorCore:
    """Obtiene el contenedor de dependencias adjunto a `app.state`."""
    return request.app.state.contenedor


async def obtener_token_actual(
    credenciales: HTTPAuthorizationCredentials | None = Depends(esquema_bearer),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> DatosTokenJWT:
    """Valida el JWT Bearer, verifica que no esté revocado en Redis y que la empresa no esté suspendida."""
    if credenciales is None or not credenciales.credentials:
        raise ErrorAutenticacion(
            "Se requiere un token de autenticación Bearer válido.",
            codigo="TOKEN_REQUERIDO",
        )

    datos = contenedor.gestor_jwt.decodificar_token(credenciales.credentials, tipo_esperado="acceso")
    if await contenedor.almacen_otp_sesiones.esta_token_revocado(datos.jti):
        raise ErrorAutenticacion(
            "La sesión actual fue cerrada o revocada.",
            codigo="TOKEN_REVOCADO",
        )

    # Si pertenece a una empresa de bus, validar en tiempo real que no esté suspendida
    if datos.empresa_id and datos.rol_activo in (
        RolUsuario.ADMIN_EMPRESA.value,
        RolUsuario.CONDUCTOR_BUS.value,
    ):
        empresa = await contenedor.repo_empresas.buscar_por_id(datos.empresa_id)
        if empresa is not None and empresa.estado_suscripcion == EstadoSuscripcionEmpresa.SUSPENDIDA:
            raise ErrorAutorizacion(
                "El acceso fue bloqueado porque la empresa se encuentra suspendida por SuperAdmin.",
                codigo="EMPRESA_SUSPENDIDA",
            )

    return datos


def requerir_roles(*roles_permitidos: RolUsuario) -> Callable[..., Any]:
    """Dependencia FastAPI que restringe el endpoint a los roles activos especificados."""
    permitidos = {rol.value for rol in roles_permitidos}

    async def _verificar_rol(
        datos_token: DatosTokenJWT = Depends(obtener_token_actual),
    ) -> DatosTokenJWT:
        if datos_token.rol_activo not in permitidos:
            raise ErrorAutorizacion(
                f"Tu rol activo ('{datos_token.rol_activo}') no tiene permisos para esta operación.",
                codigo="PERMISO_DENEGADO",
            )
        return datos_token

    return _verificar_rol
