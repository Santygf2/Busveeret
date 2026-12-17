"""Gestión de conexión asíncrona a Redis (caché OTP, revocación y Pub/Sub)."""

from typing import Any
import redis.asyncio as redis_async


class ConexionRedis:
    """Administra el cliente asíncrono de Redis."""

    def __init__(self, url: str) -> None:
        self._url = url
        self._cliente: Any = None

    def conectar(self) -> Any:
        """Inicializa el cliente async de Redis."""
        if self._cliente is None:
            self._cliente = redis_async.from_url(self._url, decode_responses=True)
        return self._cliente

    def usar_cliente_externo(self, cliente: Any) -> None:
        """Permite inyectar un cliente alternativo (ej. fakeredis en pruebas)."""
        self._cliente = cliente

    @property
    def cliente(self) -> Any:
        if self._cliente is None:
            return self.conectar()
        return self._cliente

    async def cerrar(self) -> None:
        """Cierra la conexión con Redis."""
        if self._cliente is not None:
            await self._cliente.aclose()
            self._cliente = None
