"""Adaptadores Redis para ventana deslizante GPS, Pub/Sub de alertas y rate limiting IA."""

import json
from collections.abc import AsyncIterator
from datetime import datetime, timezone
from typing import Any

from servicios.reportes_chat_ia.dominio.entidades import (
    DURACION_MINIMA_PERMANENCIA_SEGUNDOS,
    RADIO_MAXIMO_PERMANENCIA_METROS,
    PuntoGPS,
    ResultadoPermanenciaGPS,
    evaluar_ventana_permanencia_gps,
)
from servicios.reportes_chat_ia.dominio.puertos import (
    PuertoDifusorReportes,
    PuertoEvaluadorPermanenciaGPS,
    PuertoLimitadorTasa,
)

TTL_VENTANA_POSICIONES_SEGUNDOS = 600  # 10 minutos


class EvaluadorPermanenciaRedis(PuertoEvaluadorPermanenciaGPS):
    """Mantiene ventana deslizante `posiciones:{viaje_bus_id}` en Redis y evalúa 5 min / 30 m."""

    def __init__(self, cliente_redis: Any) -> None:
        self._redis = cliente_redis

    @staticmethod
    def _clave_posiciones(viaje_bus_id: str) -> str:
        return f"posiciones:{viaje_bus_id}"

    async def registrar_posicion_bus(self, viaje_bus_id: str, punto: PuntoGPS) -> None:
        clave = self._clave_posiciones(viaje_bus_id)
        dt = punto.registrado_en
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        carga = json.dumps(
            {
                "latitud": punto.latitud,
                "longitud": punto.longitud,
                "timestamp": dt.isoformat(),
            }
        )
        await self._redis.rpush(clave, carga)
        await self._redis.ltrim(clave, -240, -1)
        await self._redis.expire(clave, TTL_VENTANA_POSICIONES_SEGUNDOS)

    async def obtener_ventana_posiciones(self, viaje_bus_id: str) -> list[PuntoGPS]:
        clave = self._clave_posiciones(viaje_bus_id)
        elementos = await self._redis.lrange(clave, 0, -1)
        puntos: list[PuntoGPS] = []
        for item in elementos:
            if isinstance(item, bytes):
                item = item.decode("utf-8")
            datos = json.loads(item)
            ts_raw = datos.get("timestamp") or datos.get("registrado_en")
            dt = datetime.fromisoformat(ts_raw) if isinstance(ts_raw, str) else datetime.now(timezone.utc)
            puntos.append(
                PuntoGPS(
                    latitud=float(datos["latitud"]),
                    longitud=float(datos["longitud"]),
                    registrado_en=dt,
                )
            )
        return puntos

    async def evaluar_permanencia(
        self,
        viaje_bus_id: str,
        punto_anclaje: PuntoGPS | None = None,
        duracion_minima_segundos: int = DURACION_MINIMA_PERMANENCIA_SEGUNDOS,
        radio_maximo_metros: float = RADIO_MAXIMO_PERMANENCIA_METROS,
    ) -> ResultadoPermanenciaGPS:
        puntos = await self.obtener_ventana_posiciones(viaje_bus_id)
        return evaluar_ventana_permanencia_gps(
            puntos=puntos,
            punto_anclaje=punto_anclaje,
            duracion_minima_segundos=duracion_minima_segundos,
            radio_maximo_metros=radio_maximo_metros,
        )


class DifusorReportesRedis(PuertoDifusorReportes):
    """Difunde alertas activas de incidentes por Redis Pub/Sub para WebSockets."""

    def __init__(self, cliente_redis: Any) -> None:
        self._redis = cliente_redis

    @staticmethod
    def _canal_ruta(ruta_id: str) -> str:
        return f"ruta:{ruta_id}"

    @staticmethod
    def _canal_empresa(empresa_id: str) -> str:
        return f"empresa:{empresa_id}:alertas"

    async def publicar_alerta_ruta(self, ruta_id: str, evento: dict[str, Any]) -> None:
        await self._redis.publish(
            self._canal_ruta(ruta_id),
            json.dumps(evento, ensure_ascii=False, default=str),
        )

    async def publicar_alerta_empresa(self, empresa_id: str, evento: dict[str, Any]) -> None:
        await self._redis.publish(
            self._canal_empresa(empresa_id),
            json.dumps(evento, ensure_ascii=False, default=str),
        )

    async def suscribir_alertas_ruta(self, ruta_id: str) -> AsyncIterator[dict[str, Any]]:
        pubsub = self._redis.pubsub()
        canal = self._canal_ruta(ruta_id)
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


class LimitadorTasaRedis(PuertoLimitadorTasa):
    """Rate limiter por ventana de 60 segundos en Redis para consultas al Chat IA."""

    def __init__(self, cliente_redis: Any) -> None:
        self._redis = cliente_redis

    async def verificar_y_consumir(self, usuario_id: str, limite_por_minuto: int) -> bool:
        clave = f"busveeret:ia:rate:{usuario_id}"
        conteo = await self._redis.incr(clave)
        if conteo == 1:
            await self._redis.expire(clave, 60)
        return int(conteo) <= limite_por_minuto
