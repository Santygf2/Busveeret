"""Adaptador Redis Pub/Sub para notificaciones y seguimiento en tiempo real (Módulo 03)."""

import json
from collections.abc import AsyncIterator
from typing import Any

from servicios.viajes_particulares.dominio.puertos import PuertoNotificacionesTiempoReal


class AdaptadorRedisNotificacionesParticular(PuertoNotificacionesTiempoReal):
    """Publica y suscribe eventos de rutas y reservas particulares sobre Redis Pub/Sub."""

    def __init__(self, cliente_redis: Any) -> None:
        self._redis = cliente_redis

    @staticmethod
    def _canal_ruta(ruta_id: str) -> str:
        return f"busveeret:particular:ruta:{ruta_id}"

    @staticmethod
    def _canal_usuario(usuario_id: str) -> str:
        return f"busveeret:particular:usuario:{usuario_id}"

    async def publicar_evento_ruta(self, ruta_id: str, evento: dict[str, Any]) -> None:
        await self._redis.publish(
            self._canal_ruta(ruta_id),
            json.dumps(evento, ensure_ascii=False, default=str),
        )

    async def publicar_evento_usuario(self, usuario_id: str, evento: dict[str, Any]) -> None:
        await self._redis.publish(
            self._canal_usuario(usuario_id),
            json.dumps(evento, ensure_ascii=False, default=str),
        )

    async def _escuchar_canal(self, canal: str) -> AsyncIterator[dict[str, Any]]:
        pubsub = self._redis.pubsub()
        await pubsub.subscribe(canal)
        try:
            async for mensaje in pubsub.listen():
                if mensaje.get("type") != "message":
                    continue
                datos = mensaje.get("data")
                if isinstance(datos, bytes):
                    datos = datos.decode("utf-8")
                if isinstance(datos, str):
                    yield json.loads(datos)
        finally:
            await pubsub.unsubscribe(canal)
            await pubsub.close()

    def suscribir_ruta(self, ruta_id: str) -> AsyncIterator[dict[str, Any]]:
        return self._escuchar_canal(self._canal_ruta(ruta_id))

    def suscribir_usuario(self, usuario_id: str) -> AsyncIterator[dict[str, Any]]:
        return self._escuchar_canal(self._canal_usuario(usuario_id))
