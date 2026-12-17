"""Adaptador de Redis para códigos OTP con TTL y revocación de sesiones JWT."""

import hmac
import logging
from typing import Any

from servicios.autenticacion_core.dominio.puertos import (
    PuertoAlmacenamientoOTPYSesiones,
    PuertoNotificadorOTP,
)

logger = logging.getLogger("busveeret.otp")


class AdaptadorRedisOTPYSesiones(PuertoAlmacenamientoOTPYSesiones):
    """Almacena códigos OTP con expiración (TTL) y lista negra de JTIs revocados en Redis."""

    def __init__(self, cliente_redis: Any) -> None:
        self._redis = cliente_redis

    @staticmethod
    def _clave_otp(correo: str) -> str:
        return f"busveeret:otp:{correo.strip().lower()}"

    @staticmethod
    def _clave_revocado(jti: str) -> str:
        return f"busveeret:jwt_revocado:{jti}"

    async def guardar_otp(self, correo: str, codigo: str, ttl_segundos: int) -> None:
        await self._redis.setex(self._clave_otp(correo), ttl_segundos, codigo)

    async def verificar_y_consumir_otp(self, correo: str, codigo: str) -> bool:
        clave = self._clave_otp(correo)
        guardado = await self._redis.get(clave)
        if guardado is None:
            return False
        if isinstance(guardado, bytes):
            guardado = guardado.decode("utf-8")
        if not hmac.compare_digest(str(guardado), str(codigo)):
            return False
        await self._redis.delete(clave)
        return True

    async def revocar_token(self, jti: str, ttl_segundos: int) -> None:
        await self._redis.setex(self._clave_revocado(jti), max(1, ttl_segundos), "1")

    async def esta_token_revocado(self, jti: str) -> bool:
        return bool(await self._redis.exists(self._clave_revocado(jti)))


class NotificadorOTPLocal(PuertoNotificadorOTP):
    """Notificador OTP de desarrollo/sandbox que registra el código en log y memoria."""

    def __init__(self) -> None:
        self.ultimos_codigos: dict[str, str] = {}

    async def enviar_codigo_otp(
        self,
        destino_correo: str,
        codigo: str,
        ttl_segundos: int,
    ) -> None:
        self.ultimos_codigos[destino_correo] = codigo
        logger.info(
            "OTP generado para %s: %s (vigente por %s s)",
            destino_correo,
            codigo,
            ttl_segundos,
        )
