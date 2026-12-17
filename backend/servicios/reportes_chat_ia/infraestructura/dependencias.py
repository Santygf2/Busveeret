"""Contenedor de dependencias y seguridad JWT para el Módulo 04."""

from collections.abc import Callable
from typing import Any

from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from compartido.configuracion import Configuracion, obtener_configuracion
from compartido.dominio.excepciones import ErrorAutenticacion, ErrorAutorizacion
from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.mongodb import ConexionMongoDB
from compartido.infraestructura.redis_cliente import ConexionRedis
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT, GestorJWT
from servicios.reportes_chat_ia.dominio.puertos import (
    PuertoAsistenteIA,
    PuertoDifusorReportes,
    PuertoEvaluadorPermanenciaGPS,
    PuertoLimitadorTasa,
    PuertoRepositorioReportes,
)
from servicios.reportes_chat_ia.infraestructura.adaptadores_ia import crear_adaptador_ia
from servicios.reportes_chat_ia.infraestructura.evaluador_redis_gps import (
    DifusorReportesRedis,
    EvaluadorPermanenciaRedis,
    LimitadorTasaRedis,
)
from servicios.reportes_chat_ia.infraestructura.repositorios_mongo import (
    RepositorioReportesMongo,
)

esquema_bearer = HTTPBearer(auto_error=False)


class ContenedorReportesIA:
    """Agrupa adaptadores de infraestructura del microservicio de Reportes y Chat IA."""

    def __init__(
        self,
        configuracion: Configuracion | None = None,
        base_datos_externa: Any = None,
        cliente_redis_externo: Any = None,
        asistente_ia_externo: PuertoAsistenteIA | None = None,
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
        self.asistente_ia: PuertoAsistenteIA = (
            asistente_ia_externo or crear_adaptador_ia(self.configuracion)
        )

    @property
    def repo_reportes(self) -> PuertoRepositorioReportes:
        return RepositorioReportesMongo(self.mongo.base_datos)

    @property
    def evaluador_gps(self) -> PuertoEvaluadorPermanenciaGPS:
        return EvaluadorPermanenciaRedis(self.redis.cliente)

    @property
    def difusor(self) -> PuertoDifusorReportes:
        return DifusorReportesRedis(self.redis.cliente)

    @property
    def limitador_tasa(self) -> PuertoLimitadorTasa:
        return LimitadorTasaRedis(self.redis.cliente)


def obtener_contenedor(request: Request) -> ContenedorReportesIA:
    return request.app.state.contenedor


async def obtener_token_actual(
    credenciales: HTTPAuthorizationCredentials | None = Depends(esquema_bearer),
    contenedor: ContenedorReportesIA = Depends(obtener_contenedor),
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
