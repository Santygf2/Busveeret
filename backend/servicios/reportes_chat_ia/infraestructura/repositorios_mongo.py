"""Repositorio MongoDB (Motor) para reportes colaborativos y contexto GTFS (Módulo 04)."""

from datetime import datetime, timezone
from typing import Any

from pymongo import GEOSPHERE, ReturnDocument

from servicios.reportes_chat_ia.dominio.entidades import (
    ContextoRutaParada,
    EstadoReporte,
    OrigenReporte,
    ReporteIncidente,
    distancia_haversine_metros,
)
from servicios.reportes_chat_ia.dominio.puertos import PuertoRepositorioReportes


async def asegurar_indices_reportes(base_datos: Any) -> None:
    """Crea índices en `reportes_incidentes` para consultas por ruta, viaje y ubicación."""
    await base_datos["reportes_incidentes"].create_index(
        [("ruta_id", 1), ("estado", 1)], name="idx_reportes_ruta_estado"
    )
    await base_datos["reportes_incidentes"].create_index(
        [("viaje_bus_id", 1), ("estado", 1)], name="idx_reportes_viaje_estado"
    )
    await base_datos["reportes_incidentes"].create_index(
        [("ubicacion", GEOSPHERE)], name="idx_reportes_ubicacion_2dsphere"
    )


def _doc_a_reporte(doc: dict[str, Any]) -> ReporteIncidente:
    coords = (doc.get("ubicacion") or {}).get("coordinates") or [0.0, 0.0]
    return ReporteIncidente(
        id=doc["_id"],
        viaje_bus_id=doc["viaje_bus_id"],
        ruta_id=doc["ruta_id"],
        empresa_id=doc.get("empresa_id"),
        usuario_id=doc["usuario_id"],
        origen=OrigenReporte(doc["origen"]),
        tipo_incidente=doc["tipo_incidente"],
        descripcion=doc.get("descripcion"),
        latitud=float(coords[1]),
        longitud=float(coords[0]),
        estado=EstadoReporte(doc["estado"]),
        motivo_resolucion=doc.get("motivo_resolucion"),
        creado_en=doc["creado_en"],
        actualizado_en=doc["actualizado_en"],
        activado_en=doc.get("activado_en"),
    )


class RepositorioReportesMongo(PuertoRepositorioReportes):
    """Adaptador MongoDB para reportes Waze y lectura de rutas/paradas GTFS."""

    def __init__(self, base_datos: Any) -> None:
        self._col = base_datos["reportes_incidentes"]
        self._rutas_bus = base_datos["rutas_bus"]

    async def crear_reporte(self, reporte: ReporteIncidente) -> ReporteIncidente:
        doc = {
            "_id": reporte.id,
            "viaje_bus_id": reporte.viaje_bus_id,
            "ruta_id": reporte.ruta_id,
            "empresa_id": reporte.empresa_id,
            "usuario_id": reporte.usuario_id,
            "origen": reporte.origen.value,
            "tipo_incidente": reporte.tipo_incidente,
            "descripcion": reporte.descripcion,
            "ubicacion": {
                "type": "Point",
                "coordinates": [reporte.longitud, reporte.latitud],
            },
            "estado": reporte.estado.value,
            "motivo_resolucion": reporte.motivo_resolucion,
            "creado_en": reporte.creado_en,
            "actualizado_en": reporte.actualizado_en,
            "activado_en": reporte.activado_en,
        }
        await self._col.insert_one(doc)
        return reporte

    async def obtener_reporte_por_id(self, reporte_id: str) -> ReporteIncidente | None:
        doc = await self._col.find_one({"_id": reporte_id})
        return _doc_a_reporte(doc) if doc else None

    async def actualizar_estado_reporte(
        self,
        reporte_id: str,
        nuevo_estado: EstadoReporte,
        motivo_resolucion: str | None = None,
        activado_en: datetime | None = None,
    ) -> ReporteIncidente | None:
        cambios: dict[str, Any] = {
            "estado": nuevo_estado.value,
            "actualizado_en": datetime.now(timezone.utc),
        }
        if motivo_resolucion is not None:
            cambios["motivo_resolucion"] = motivo_resolucion
        if activado_en is not None:
            cambios["activado_en"] = activado_en

        doc = await self._col.find_one_and_update(
            {"_id": reporte_id},
            {"$set": cambios},
            return_document=ReturnDocument.AFTER,
        )
        return _doc_a_reporte(doc) if doc else None

    async def listar_reportes_activos_ruta(self, ruta_id: str) -> list[ReporteIncidente]:
        cursor = self._col.find({"ruta_id": ruta_id, "estado": EstadoReporte.ACTIVO.value})
        docs = await cursor.to_list(length=100)
        return [_doc_a_reporte(d) for d in docs]

    async def listar_reportes_pendientes_viaje(self, viaje_bus_id: str) -> list[ReporteIncidente]:
        cursor = self._col.find(
            {
                "viaje_bus_id": viaje_bus_id,
                "estado": EstadoReporte.PENDIENTE_VALIDACION.value,
            }
        )
        docs = await cursor.to_list(length=100)
        return [_doc_a_reporte(d) for d in docs]

    async def listar_reportes_activos_pasajero_viaje(
        self, viaje_bus_id: str
    ) -> list[ReporteIncidente]:
        cursor = self._col.find(
            {
                "viaje_bus_id": viaje_bus_id,
                "origen": OrigenReporte.PASAJERO.value,
                "estado": EstadoReporte.ACTIVO.value,
            }
        )
        docs = await cursor.to_list(length=100)
        return [_doc_a_reporte(d) for d in docs]

    async def buscar_rutas_y_paradas_cercanas(
        self,
        latitud: float | None,
        longitud: float | None,
        radio_metros: float = 2500.0,
        texto_consulta: str | None = None,
    ) -> list[ContextoRutaParada]:
        docs = await self._rutas_bus.find({"activa": {"$ne": False}}).to_list(length=100)
        resultados: list[ContextoRutaParada] = []

        for doc in docs:
            paradas = doc.get("paradas") or []
            geometria = doc.get("geometria") or {}
            coords = geometria.get("coordinates") or []

            mejor_parada: str | None = None
            mejor_dist = float("inf")

            if latitud is not None and longitud is not None:
                for p in paradas:
                    p_lat = p.get("latitud")
                    p_lon = p.get("longitud")
                    if p_lat is not None and p_lon is not None:
                        d = distancia_haversine_metros(latitud, longitud, float(p_lat), float(p_lon))
                        if d < mejor_dist:
                            mejor_dist = d
                            mejor_parada = p.get("nombre")
                for punto in coords:
                    d = distancia_haversine_metros(latitud, longitud, float(punto[1]), float(punto[0]))
                    if d < mejor_dist:
                        mejor_dist = d
                if mejor_dist > radio_metros:
                    continue
            else:
                mejor_dist = 0.0
                if paradas:
                    mejor_parada = paradas[0].get("nombre")

            resultados.append(
                ContextoRutaParada(
                    ruta_id=str(doc["_id"]),
                    nombre_ruta=str(doc.get("nombre") or "Ruta sin nombre"),
                    origen=str(doc.get("origen") or ""),
                    destino=str(doc.get("destino") or ""),
                    parada_cercana=mejor_parada,
                    distancia_metros=round(mejor_dist, 1) if mejor_dist != float("inf") else 0.0,
                )
            )

        resultados.sort(key=lambda r: r.distancia_metros)
        return resultados[:5]
