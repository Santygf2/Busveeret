"""Adaptador de cálculo de ETA sobre motores Open Source OSRM / Valhalla (OSM Colombia)."""

import logging
import httpx

from compartido.configuracion import Configuracion
from compartido.dominio.excepciones import ErrorIntegracionExterna
from servicios.flota_bus_gtfs.dominio.entidades import distancia_haversine_metros
from servicios.flota_bus_gtfs.dominio.puertos import (
    PuertoCalculoETA,
    ResultadoCalculoETA,
)

logger = logging.getLogger("busveeret.ruteo")


class AdaptadorOSRMValhalla(PuertoCalculoETA):
    """Consulta OSRM o Valhalla self-hosted para ETA real en calle, con fallback geodésico opcional."""

    def __init__(self, configuracion: Configuracion) -> None:
        self._motor = configuracion.ruteo_motor.strip().lower()
        self._url_base = configuracion.ruteo_url_base.rstrip("/")
        self._velocidad_fallback_kmh = max(5.0, configuracion.ruteo_velocidad_fallback_kmh)
        self._usar_fallback = configuracion.ruteo_usar_fallback_local

    async def calcular_eta(
        self,
        lat_origen: float,
        lon_origen: float,
        lat_destino: float,
        lon_destino: float,
    ) -> ResultadoCalculoETA:
        try:
            if self._motor == "valhalla":
                return await self._consultar_valhalla(lat_origen, lon_origen, lat_destino, lon_destino)
            return await self._consultar_osrm(lat_origen, lon_origen, lat_destino, lon_destino)
        except Exception as exc:
            if not self._usar_fallback:
                raise ErrorIntegracionExterna(
                    f"No fue posible calcular el ETA con {self._motor}: {exc}",
                    codigo="ERROR_MOTOR_RUTEO",
                ) from exc
            logger.debug("Fallback Haversine para ETA (%s no disponible): %s", self._motor, exc)
            return self._calcular_fallback_haversine(lat_origen, lon_origen, lat_destino, lon_destino)

    async def _consultar_osrm(
        self,
        lat_origen: float,
        lon_origen: float,
        lat_destino: float,
        lon_destino: float,
    ) -> ResultadoCalculoETA:
        url = (
            f"{self._url_base}/route/v1/driving/"
            f"{lon_origen},{lat_origen};{lon_destino},{lat_destino}"
        )
        async with httpx.AsyncClient(timeout=3.0) as cliente:
            respuesta = await cliente.get(url, params={"overview": "false", "radiuses": "300;300"})
            respuesta.raise_for_status()
            datos = respuesta.json()

        rutas = datos.get("routes") or []
        if not rutas:
            raise ValueError("OSRM no retornó rutas para las coordenadas indicadas.")

        distancia_m = float(rutas[0]["distance"])
        duracion_s = float(rutas[0]["duration"])
        return ResultadoCalculoETA(
            distancia_metros=round(distancia_m, 1),
            duracion_segundos=round(duracion_s, 1),
            eta_minutos=round(duracion_s / 60.0, 1),
            motor_utilizado="osrm",
        )

    async def _consultar_valhalla(
        self,
        lat_origen: float,
        lon_origen: float,
        lat_destino: float,
        lon_destino: float,
    ) -> ResultadoCalculoETA:
        url = f"{self._url_base}/route"
        cuerpo = {
            "locations": [
                {"lat": lat_origen, "lon": lon_origen},
                {"lat": lat_destino, "lon": lon_destino},
            ],
            "costing": "bus",
            "units": "kilometers",
        }
        async with httpx.AsyncClient(timeout=3.0) as cliente:
            respuesta = await cliente.post(url, json=cuerpo)
            respuesta.raise_for_status()
            datos = respuesta.json()

        resumen = datos["trip"]["summary"]
        distancia_m = float(resumen["length"]) * 1000.0
        duracion_s = float(resumen["time"])
        return ResultadoCalculoETA(
            distancia_metros=round(distancia_m, 1),
            duracion_segundos=round(duracion_s, 1),
            eta_minutos=round(duracion_s / 60.0, 1),
            motor_utilizado="valhalla",
        )

    def _calcular_fallback_haversine(
        self,
        lat_origen: float,
        lon_origen: float,
        lat_destino: float,
        lon_destino: float,
    ) -> ResultadoCalculoETA:
        # Factor 1.25 aproxima la sinuosidad vial urbana sobre distancia geodésica
        distancia_m = distancia_haversine_metros(lat_origen, lon_origen, lat_destino, lon_destino) * 1.25
        velocidad_ms = self._velocidad_fallback_kmh / 3.6
        duracion_s = distancia_m / velocidad_ms if velocidad_ms > 0 else 0.0
        return ResultadoCalculoETA(
            distancia_metros=round(distancia_m, 1),
            duracion_segundos=round(duracion_s, 1),
            eta_minutos=round(duracion_s / 60.0, 1),
            motor_utilizado="fallback_haversine",
        )
