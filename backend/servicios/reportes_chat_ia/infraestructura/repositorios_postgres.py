"""Repositorio PostgreSQL/PostGIS para reportes colaborativos y contexto GTFS (Módulo 04)."""

from datetime import datetime, timezone
from typing import Any

from compartido.infraestructura.persistencia import ConflictoUnicidad


from servicios.reportes_chat_ia.dominio.entidades import (
    ContextoRutaParada,
    EstadoReporte,
    OrigenReporte,
    ReporteIncidente,
)
from servicios.reportes_chat_ia.dominio.puertos import PuertoRepositorioReportes


def _doc_a_reporte(doc: dict[str, Any]) -> ReporteIncidente:
    coords = (doc.get("ubicacion") or {}).get("coordinates") or [0.0, 0.0]
    return ReporteIncidente(
        id=doc["id"],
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


class RepositorioReportesPostgres(PuertoRepositorioReportes):
    """Adaptador PostgreSQL para reportes Waze y lectura de rutas/paradas GTFS."""

    def __init__(self, base_datos: Any) -> None:
        self._col = base_datos["reportes_incidentes"]
        self._rutas_bus = base_datos["rutas_bus"]

    async def crear_reporte(self, reporte: ReporteIncidente) -> ReporteIncidente:
        doc = {
            "id": reporte.id,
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
        await self._col.insertar(doc)
        return reporte

    async def obtener_reporte_por_id(self, reporte_id: str) -> ReporteIncidente | None:
        doc = await self._col.obtener({"id": reporte_id})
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

        doc = await self._col.actualizar_una(
            {"id": reporte_id},
            cambios,
        )
        return _doc_a_reporte(doc) if doc else None

    async def listar_reportes_activos_ruta(
        self, ruta_id: str
    ) -> list[ReporteIncidente]:
        docs = await self._col.listar(
            {"ruta_id": ruta_id, "estado": EstadoReporte.ACTIVO.value}, limite=100
        )
        return [_doc_a_reporte(d) for d in docs]

    async def listar_reportes_pendientes_viaje(
        self, viaje_bus_id: str
    ) -> list[ReporteIncidente]:
        docs = await self._col.listar(
            {
                "viaje_bus_id": viaje_bus_id,
                "estado": EstadoReporte.PENDIENTE_VALIDACION.value,
            },
            limite=100,
        )
        return [_doc_a_reporte(d) for d in docs]

    async def listar_reportes_activos_pasajero_viaje(
        self, viaje_bus_id: str
    ) -> list[ReporteIncidente]:
        docs = await self._col.listar(
            {
                "viaje_bus_id": viaje_bus_id,
                "origen": OrigenReporte.PASAJERO.value,
                "estado": EstadoReporte.ACTIVO.value,
            },
            limite=100,
        )
        return [_doc_a_reporte(d) for d in docs]

    async def buscar_rutas_y_paradas_cercanas(
        self,
        latitud: float | None,
        longitud: float | None,
        radio_metros: float = 2500.0,
        texto_consulta: str | None = None,
    ) -> list[ContextoRutaParada]:
        filtro = {"activa": True}
        if latitud is not None and longitud is not None:
            docs = await self._rutas_bus.cercanas(
                filtro, latitud, longitud, radio_metros, limite=5
            )
        else:
            docs = await self._rutas_bus.listar(filtro, limite=5)
        return [
            ContextoRutaParada(
                ruta_id=doc["id"],
                nombre_ruta=doc["nombre"],
                origen=doc.get("origen") or "",
                destino=doc.get("destino") or "",
                parada_cercana=doc.get("parada_cercana")
                if latitud is not None and longitud is not None
                else next((p["nombre"] for p in doc.get("paradas", [])), None),
                distancia_metros=round(doc.get("distancia_metros", 0.0), 1),
            )
            for doc in docs
        ]
