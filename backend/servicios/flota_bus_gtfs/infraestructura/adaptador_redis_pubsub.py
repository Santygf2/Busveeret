"""Adaptador Redis Pub/Sub y ventana deslizante de telemetría GPS para el Módulo 02."""

from collections.abc import AsyncIterator
import json
from typing import Any

from servicios.flota_bus_gtfs.dominio.entidades import ViajeBusActivo
from servicios.flota_bus_gtfs.dominio.puertos import PuertoPublicadorTiempoReal

TTL_VENTANA_POSICIONES_SEG = 600  # 10 minutos (usado también por Módulo 04 Waze 5 min / 30 m)


class AdaptadorRedisTiempoReal(PuertoPublicadorTiempoReal):
    """Publica posiciones GTFS-RT y eventos por Redis Pub/Sub (`ruta:{id}`, `empresa:{id}`)."""

    def __init__(self, cliente_redis: Any) -> None:
        self._redis = cliente_redis

    @staticmethod
    def canal_ruta(ruta_id: str) -> str:
        return f"ruta:{ruta_id}"

    @staticmethod
    def canal_empresa(empresa_id: str) -> str:
        return f"empresa:{empresa_id}"

    @staticmethod
    def clave_ventana_posiciones(viaje_id: str) -> str:
        return f"posiciones:{viaje_id}"

    async def publicar_posicion_bus(
        self,
        viaje: ViajeBusActivo,
        evento_gtfs_rt: dict[str, Any],
    ) -> None:
        mensaje = {
            "tipo": "posicion_bus",
            "viaje_id": viaje.id,
            "ruta_id": viaje.ruta_id,
            "empresa_id": viaje.empresa_id,
            "conductor_id": viaje.conductor_id,
            "latitud": viaje.latitud,
            "longitud": viaje.longitud,
            "velocidad_kmh": viaje.velocidad_kmh,
            "rumbo_grados": viaje.rumbo_grados,
            "timestamp": viaje.ultima_actualizacion.isoformat(),
            "gtfs_rt": evento_gtfs_rt,
        }
        serializado = json.dumps(mensaje)

        # Guardar punto en ventana deslizante de 10 min en Redis para telemetría/reportes Waze
        clave_pos = self.clave_ventana_posiciones(viaje.id)
        muestra = json.dumps(
            {
                "lat": viaje.latitud,
                "lon": viaje.longitud,
                "vel": viaje.velocidad_kmh,
                "ts": viaje.ultima_actualizacion.timestamp(),
            }
        )
        await self._redis.rpush(clave_pos, muestra)
        await self._redis.ltrim(clave_pos, -200, -1)
        await self._redis.expire(clave_pos, TTL_VENTANA_POSICIONES_SEG)

        # Publicar en canales Pub/Sub para pasajeros y dashboard de empresa
        await self._redis.publish(self.canal_ruta(viaje.ruta_id), serializado)
        await self._redis.publish(self.canal_empresa(viaje.empresa_id), serializado)

    async def publicar_evento_ruta(
        self,
        ruta_id: str,
        empresa_id: str,
        evento: dict[str, Any],
    ) -> None:
        serializado = json.dumps(evento)
        await self._redis.publish(self.canal_ruta(ruta_id), serializado)
        await self._redis.publish(self.canal_empresa(empresa_id), serializado)

    async def suscribir_canales(self, canales: list[str]) -> AsyncIterator[dict[str, Any]]:
        if not canales:
            return
        pubsub = self._redis.pubsub()
        await pubsub.subscribe(*canales)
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
            await pubsub.unsubscribe(*canales)
            await pubsub.aclose()
