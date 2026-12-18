"""Adaptador de Redis para códigos OTP con TTL y revocación de sesiones JWT."""

import hmac
from uuid import uuid4

from redis.exceptions import WatchError

from compartido.dominio.excepciones import ErrorConflicto
from typing import Any

from servicios.autenticacion_core.dominio.puertos import (
    PuertoAlmacenamientoOTPYSesiones,
    PuertoNotificadorOTP,
)


class AdaptadorRedisOTPYSesiones(PuertoAlmacenamientoOTPYSesiones):
    """Almacena códigos OTP con expiración (TTL) y lista negra de JTIs revocados en Redis."""

    def __init__(self, cliente_redis: Any, reenvio: int = 30, intentos: int = 5) -> None:
        self._redis = cliente_redis
        self._reenvio = reenvio
        self._intentos = intentos

    @staticmethod
    def _clave_otp(correo: str) -> str:
        return f"busveeret:otp:{correo.strip().lower()}"

    @staticmethod
    def _clave_revocado(jti: str) -> str:
        return f"busveeret:jwt_revocado:{jti}"

    async def guardar_otp(self, correo: str, codigo: str, ttl_segundos: int) -> None:
        await self._redis.setex(self._clave_otp(correo), ttl_segundos, codigo)

    async def emitir_otp(
        self, correo: str, codigo: str, ttl: int, notificador: PuertoNotificadorOTP
    ) -> None:
        bloqueo = f"{self._clave_otp(correo)}:envio"
        marca = uuid4().hex
        if not await self._redis.set(bloqueo, marca, nx=True, ex=180):
            raise ErrorConflicto("Espera antes de solicitar otro código.", codigo="OTP_REENVIO_LIMITADO")
        entregado = False
        try:
            await notificador.enviar_codigo_otp(correo, codigo, ttl)
            entregado = True
        finally:
            async with self._redis.pipeline(transaction=True) as operacion:
                try:
                    await operacion.watch(bloqueo)
                    if await operacion.get(bloqueo) == marca:
                        operacion.multi()
                        if entregado:
                            operacion.set(self._clave_otp(correo), codigo, ex=ttl)
                            operacion.expire(bloqueo, self._reenvio)
                        else:
                            operacion.delete(bloqueo)
                        await operacion.execute()
                    elif entregado:
                        raise ErrorConflicto("Solicita un nuevo código.", codigo="OTP_REENVIO_LIMITADO")
                except WatchError:
                    if entregado:
                        raise ErrorConflicto("Solicita un nuevo código.", codigo="OTP_REENVIO_LIMITADO") from None

    async def verificar_y_consumir_otp(self, correo: str, codigo: str) -> bool:
        clave = self._clave_otp(correo)
        while True:
            async with self._redis.pipeline(transaction=True) as operacion:
                try:
                    await operacion.watch(clave)
                    valor = await operacion.get(clave)
                    if valor is None:
                        return False
                    guardado, _, fallos = valor.partition(":")
                    coincide = hmac.compare_digest(guardado.encode(), codigo.encode())
                    intento = int(fallos or "0") + 1
                    operacion.multi()
                    if coincide or intento >= self._intentos:
                        operacion.delete(clave)
                    else:
                        operacion.set(clave, f"{guardado}:{intento}", keepttl=True, xx=True)
                    resultado = await operacion.execute()
                    return coincide and resultado[0] == 1
                except WatchError:
                    continue

    async def revocar_token(self, jti: str, ttl_segundos: int) -> None:
        await self._redis.setex(self._clave_revocado(jti), max(1, ttl_segundos), "1")

    async def esta_token_revocado(self, jti: str) -> bool:
        return bool(await self._redis.exists(self._clave_revocado(jti)))


class NotificadorOTPLocal(PuertoNotificadorOTP):
    """Notificador OTP de desarrollo/sandbox que conserva el código solo en memoria."""

    def __init__(self) -> None:
        self.ultimos_codigos: dict[str, str] = {}

    async def enviar_codigo_otp(
        self,
        destino_correo: str,
        codigo: str,
        ttl_segundos: int,
    ) -> None:
        self.ultimos_codigos[destino_correo] = codigo
