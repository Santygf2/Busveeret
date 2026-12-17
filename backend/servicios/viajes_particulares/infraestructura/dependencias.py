"""Contenedor de dependencias y middlewares JWT por rol para el Módulo 03."""

from collections.abc import Callable
from typing import Any

from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from compartido.configuracion import Configuracion, obtener_configuracion
from compartido.dominio.excepciones import ErrorAutenticacion, ErrorAutorizacion
from compartido.dominio.puertos_almacenamiento import PuertoAlmacenamientoArchivos
from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.almacenamiento_local import AdaptadorAlmacenamientoLocal
from compartido.infraestructura.mongodb import ConexionMongoDB
from compartido.infraestructura.redis_cliente import ConexionRedis
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT, GestorJWT
from servicios.viajes_particulares.dominio.puertos import (
    PuertoNotificacionesTiempoReal,
    PuertoRepositorioMascotas,
    PuertoRepositorioParticulares,
)
from servicios.viajes_particulares.infraestructura.adaptador_redis_notificaciones import (
    AdaptadorRedisNotificacionesParticular,
)
from servicios.viajes_particulares.infraestructura.repositorios_mongo import (
    RepositorioMascotasMongo,
    RepositorioParticularesMongo,
)

esquema_bearer = HTTPBearer(auto_error=False)


class ContenedorParticular:
    """Agrupa los adaptadores de infraestructura del microservicio de Viajes Particulares."""

    def __init__(
        self,
        configuracion: Configuracion | None = None,
        base_datos_externa: Any = None,
        cliente_redis_externo: Any = None,
        almacenamiento_externo: PuertoAlmacenamientoArchivos | None = None,
    ) -> None:
        self.configuracion = configuracion or obtener_configuracion()
        self.mongo = ConexionMongoDB(
            uri=self.configuracion.mongodb_uri,
            nombre_base_datos=self.configuracion.mongodb_base_datos,
        )
        if base_datos_externa is not None:
            self.mongo.usar_base_datos_externa(base_datos_externa)
        elif self.configuracion.modo_memoria:
            from mongomock_motor import AsyncMongoMockClient

            cliente_mock = AsyncMongoMockClient()
            self.mongo.usar_base_datos_externa(
                cliente_mock[self.configuracion.mongodb_base_datos]
            )

        self.redis = ConexionRedis(url=self.configuracion.redis_url)
        if cliente_redis_externo is not None:
            self.redis.usar_cliente_externo(cliente_redis_externo)
        elif self.configuracion.modo_memoria:
            import fakeredis.aioredis

            self.redis.usar_cliente_externo(
                fakeredis.aioredis.FakeRedis(decode_responses=True)
            )

        self.gestor_jwt = GestorJWT(self.configuracion)
        self.almacenamiento: PuertoAlmacenamientoArchivos = (
            almacenamiento_externo
            or AdaptadorAlmacenamientoLocal(
                directorio_base=self.configuracion.almacenamiento_directorio_local,
                url_base=self.configuracion.almacenamiento_url_base,
            )
        )

    @property
    def repo_mascotas(self) -> PuertoRepositorioMascotas:
        return RepositorioMascotasMongo(self.mongo.base_datos)

    @property
    def repo_particulares(self) -> PuertoRepositorioParticulares:
        return RepositorioParticularesMongo(self.mongo.base_datos)

    @property
    def notificaciones(self) -> PuertoNotificacionesTiempoReal:
        return AdaptadorRedisNotificacionesParticular(self.redis.cliente)


def obtener_contenedor(request: Request) -> ContenedorParticular:
    return request.app.state.contenedor


async def obtener_token_actual(
    credenciales: HTTPAuthorizationCredentials | None = Depends(esquema_bearer),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> DatosTokenJWT:
    if credenciales is None or not credenciales.credentials:
        raise ErrorAutenticacion(
            "Se requiere un token de autenticación Bearer válido.",
            codigo="TOKEN_REQUERIDO",
        )
    datos = contenedor.gestor_jwt.decodificar_token(
        credenciales.credentials, tipo_esperado="acceso"
    )
    revocado = await contenedor.redis.cliente.exists(f"busveeret:jwt_revocado:{datos.jti}")
    if revocado:
        raise ErrorAutenticacion("La sesión actual fue revocada.", codigo="TOKEN_REVOCADO")
    return datos


def requerir_roles(*roles_permitidos: RolUsuario) -> Callable[..., Any]:
    permitidos = {rol.value for rol in roles_permitidos}

    async def _verificar(
        datos_token: DatosTokenJWT = Depends(obtener_token_actual),
    ) -> DatosTokenJWT:
        if datos_token.rol_activo not in permitidos:
            raise ErrorAutorizacion(
                f"Tu rol activo ('{datos_token.rol_activo}') no tiene permisos para esta operación.",
                codigo="PERMISO_DENEGADO",
            )
        return datos_token

    return _verificar
