"""Esquemas HTTP Pydantic en español para el Módulo 04 (Reportes Waze y Chat IA)."""

from datetime import datetime

from pydantic import BaseModel, Field

from servicios.reportes_chat_ia.dominio.entidades import (
    ContextoRutaParada,
    EstadoReporte,
    OrigenReporte,
    ReporteIncidente,
    RespuestaAsistente,
    TipoIncidenteConductor,
    TipoIncidentePasajero,
)


class SolicitudReporteConductor(BaseModel):
    """Reporte de anomalía operativa enviado por un Conductor de Bus."""

    viaje_bus_id: str = Field(..., min_length=2)
    ruta_id: str = Field(..., min_length=2)
    tipo_incidente: TipoIncidenteConductor
    latitud: float = Field(..., ge=-90, le=90, examples=[6.2442])
    longitud: float = Field(..., ge=-180, le=180, examples=[-75.5812])
    descripcion: str | None = Field(default=None, max_length=300)


class SolicitudReportePasajero(BaseModel):
    """Reporte colaborativo estilo Waze enviado por un Pasajero sobre un bus."""

    viaje_bus_id: str = Field(..., min_length=2)
    ruta_id: str = Field(..., min_length=2)
    tipo_incidente: TipoIncidentePasajero
    latitud: float = Field(..., ge=-90, le=90, examples=[6.2442])
    longitud: float = Field(..., ge=-180, le=180, examples=[-75.5812])
    descripcion: str | None = Field(default=None, max_length=300)


class SolicitudPosicionReevaluacion(BaseModel):
    """Muestra GPS de telemetría usada para reevaluar la regla 5 min / 30 m."""

    latitud: float = Field(..., ge=-90, le=90)
    longitud: float = Field(..., ge=-180, le=180)
    registrado_en: datetime | None = None


class RespuestaReporteIncidente(BaseModel):
    """Representación HTTP de un reporte de incidente."""

    id: str
    viaje_bus_id: str
    ruta_id: str
    empresa_id: str | None
    usuario_id: str
    origen: OrigenReporte
    tipo_incidente: str
    descripcion: str | None
    latitud: float
    longitud: float
    estado: EstadoReporte
    motivo_resolucion: str | None
    creado_en: datetime
    actualizado_en: datetime
    activado_en: datetime | None

    @classmethod
    def desde_entidad(cls, r: ReporteIncidente) -> "RespuestaReporteIncidente":
        return cls(
            id=r.id,
            viaje_bus_id=r.viaje_bus_id,
            ruta_id=r.ruta_id,
            empresa_id=r.empresa_id,
            usuario_id=r.usuario_id,
            origen=r.origen,
            tipo_incidente=r.tipo_incidente,
            descripcion=r.descripcion,
            latitud=r.latitud,
            longitud=r.longitud,
            estado=r.estado,
            motivo_resolucion=r.motivo_resolucion,
            creado_en=r.creado_en,
            actualizado_en=r.actualizado_en,
            activado_en=r.activado_en,
        )


class SolicitudConsultaIA(BaseModel):
    """Consulta del usuario al Asistente de IA de transporte."""

    mensaje: str = Field(
        ...,
        min_length=2,
        max_length=500,
        examples=["¿Dónde puedo coger el bus para la estación más cercana?"],
    )
    latitud: float | None = Field(default=None, ge=-90, le=90, examples=[6.2442])
    longitud: float | None = Field(default=None, ge=-180, le=180, examples=[-75.5812])


class ParadaRecomendadaHTTP(BaseModel):
    """Parada o ruta real extraída de MongoDB/GTFS."""

    ruta_id: str
    nombre_ruta: str
    origen: str
    destino: str
    parada_cercana: str | None
    distancia_metros: float

    @classmethod
    def desde_entidad(cls, item: ContextoRutaParada) -> "ParadaRecomendadaHTTP":
        return cls(
            ruta_id=item.ruta_id,
            nombre_ruta=item.nombre_ruta,
            origen=item.origen,
            destino=item.destino,
            parada_cercana=item.parada_cercana,
            distancia_metros=item.distancia_metros,
        )


class RespuestaConsultaIA(BaseModel):
    """Respuesta estandarizada del Asistente de IA de transporte."""

    respuesta: str
    es_dominio_transporte: bool
    proveedor: str
    paradas_recomendadas: list[ParadaRecomendadaHTTP]

    @classmethod
    def desde_entidad(cls, res: RespuestaAsistente) -> "RespuestaConsultaIA":
        return cls(
            respuesta=res.respuesta,
            es_dominio_transporte=res.es_dominio_transporte,
            proveedor=res.proveedor,
            paradas_recomendadas=[
                ParadaRecomendadaHTTP.desde_entidad(p) for p in res.paradas_recomendadas
            ],
        )
