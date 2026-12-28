"""Esquemas Pydantic (contratos HTTP/OpenAPI en español) del Módulo 02: Flota de Buses y GTFS-RT."""

from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field


# === Turnos y Conductores de Bus ===


class TurnoHorarioDTO(BaseModel):
    """Turno de trabajo asignado a un conductor de bus."""

    hora_inicio: str = Field(..., examples=["06:00"], description="Hora de inicio en formato 24h (HH:MM).")
    hora_fin: str = Field(..., examples=["14:00"], description="Hora de fin en formato 24h (HH:MM).")
    dia_semana: int | None = Field(
        default=None,
        ge=0,
        le=6,
        description="0=lunes .. 6=domingo. Si se omite (`null`), aplica todos los días.",
    )


class CrearConductorBusPeticion(BaseModel):
    """Alta de un conductor de bus desde el dashboard de empresa."""

    cedula: str = Field(..., min_length=4, max_length=30, examples=["1020304050"])
    nombre: str = Field(..., min_length=2, max_length=120, examples=["Carlos Ramírez"])
    horarios_turno: list[TurnoHorarioDTO] = Field(default_factory=list)
    ruta_habitual_id: str | None = None


class ActualizarConductorBusPeticion(BaseModel):
    """Edición parcial de conductor, turnos o estado activo."""

    nombre: str | None = Field(default=None, min_length=2, max_length=120)
    horarios_turno: list[TurnoHorarioDTO] | None = None
    ruta_habitual_id: str | None = None
    activo: bool | None = None


class ConductorBusRespuesta(BaseModel):
    """Representación de un conductor de bus vinculado a la empresa."""

    id: str
    empresa_id: str
    cedula: str
    nombre: str
    horarios_turno: list[TurnoHorarioDTO]
    ruta_habitual_id: str | None = None
    activo: bool
    creado_en: datetime


# === Rutas, Paradas y Desvíos ===


class ParadaBusDTO(BaseModel):
    """Paradero oficial opcional en una ruta de bus."""

    id: str | None = None
    nombre: str = Field(..., min_length=2, max_length=120, examples=["Estación Universidades"])
    latitud: float = Field(..., ge=-90.0, le=90.0, examples=[3.375])
    longitud: float = Field(..., ge=-180.0, le=180.0, examples=[-76.533])
    orden: int = Field(..., ge=1, examples=[1])
    referencia: str | None = Field(default=None, examples=["Frente a la portería principal"])


class ParadaBusPeticion(ParadaBusDTO):
    """Paradero enviado por la empresa. El límite va solo aquí para poder leer datos anteriores."""

    referencia: str | None = Field(
        default=None, max_length=120, examples=["Frente a la portería principal"]
    )


class DesvioRutaRespuesta(BaseModel):
    """Desvío temporal activo en una ruta."""

    motivo: str
    geometria: dict[str, Any]
    paradas_alternas: list[ParadaBusDTO] = Field(default_factory=list)
    activo: bool
    actualizado_en: datetime


class CrearRutaBusPeticion(BaseModel):
    """Creación de ruta habitual de bus con trazado GeoJSON LineString y paradas opcionales."""

    nombre: str = Field(..., min_length=2, max_length=120, examples=["Ruta E21 - Norte Sur"])
    origen: str = Field(..., min_length=2, max_length=120, examples=["Terminal Menga"])
    destino: str = Field(..., min_length=2, max_length=120, examples=["Universidades"])
    tarifa_cop: int = Field(..., ge=0, examples=[2900])
    geometria: dict[str, Any] = Field(
        ...,
        description="GeoJSON LineString: {'type': 'LineString', 'coordinates': [[lon, lat], ...]}",
        examples=[{"type": "LineString", "coordinates": [[-76.53, 3.45], [-76.533, 3.375]]}],
    )
    duracion_estimada_min: int = Field(..., gt=0, examples=[50])
    usa_paradas: bool = False
    paradas: list[ParadaBusPeticion] = Field(default_factory=list)
    conductores_asignados: list[str] = Field(default_factory=list)


class ActualizarRutaBusPeticion(BaseModel):
    """Actualización de datos de ruta o configuración de paradas."""

    nombre: str | None = None
    origen: str | None = None
    destino: str | None = None
    tarifa_cop: int | None = Field(default=None, ge=0)
    geometria: dict[str, Any] | None = None
    duracion_estimada_min: int | None = Field(default=None, gt=0)
    usa_paradas: bool | None = None
    paradas: list[ParadaBusPeticion] | None = None
    conductores_asignados: list[str] | None = None
    activa: bool | None = None


class ConfigurarDesvioPeticion(BaseModel):
    """Activación o desactivación de un desvío temporal por cierres viales o eventos."""

    activo: bool
    motivo: str = Field(
        default="", max_length=80, examples=["Cierre vial por ciclovía dominical"]
    )
    geometria: dict[str, Any] | None = None
    paradas_alternas: list[ParadaBusPeticion] = Field(default_factory=list)


class RutaBusRespuesta(BaseModel):
    """Representación de una ruta de bus con su geometría habitual y desvío vigente."""

    id: str
    empresa_id: str
    nombre: str
    origen: str
    destino: str
    tarifa_cop: int
    geometria: dict[str, Any]
    geometria_vigente: dict[str, Any]
    duracion_estimada_min: int
    usa_paradas: bool
    paradas: list[ParadaBusDTO]
    desvio_activo: DesvioRutaRespuesta | None = None
    conductores_asignados: list[str]
    activa: bool


# === Operación Conductor de Bus y Viaje Activo ===


class IniciarViajeBusPeticion(BaseModel):
    """Solicitud del conductor para iniciar una ruta (sujeta a regla de 10 min y fin de turno)."""

    ruta_id: str
    latitud_inicial: float = Field(..., ge=-90.0, le=90.0, examples=[3.4516])
    longitud_inicial: float = Field(..., ge=-180.0, le=180.0, examples=[-76.532])


class TelemetriaBusPeticion(BaseModel):
    """Punto GPS enviado por el conductor mientras la ruta está en curso."""

    latitud: float = Field(..., ge=-90.0, le=90.0, examples=[3.4402])
    longitud: float = Field(..., ge=-180.0, le=180.0, examples=[-76.5315])
    velocidad_kmh: float = Field(default=0.0, ge=0.0, examples=[32.5])
    rumbo_grados: float = Field(default=0.0, ge=0.0, le=360.0, examples=[180.0])


class ViajeBusActivoRespuesta(BaseModel):
    """Estado de un viaje de bus en curso o finalizado."""

    id: str
    ruta_id: str
    empresa_id: str
    conductor_id: str
    latitud: float
    longitud: float
    velocidad_kmh: float
    rumbo_grados: float
    estado: str
    iniciado_en: datetime
    fin_turno_en: datetime
    finalizado_en: datetime | None = None
    ultima_actualizacion: datetime


class TableroFlotaRespuesta(BaseModel):
    """Resumen en tiempo real para el Dashboard de Empresa."""

    empresa_id: str
    total_conductores: int
    conductores_habilitados: int
    conductores_en_ruta: int
    viajes_activos: list[ViajeBusActivoRespuesta]


# === Pasajero: Búsqueda y Ficha Informativa ===


class ETARespuesta(BaseModel):
    """Cálculo de tiempo estimado de llegada y umbral de alerta de voz (5, 3 o 1 min)."""

    distancia_metros: float
    duracion_segundos: float
    eta_minutos: float
    motor_utilizado: str
    umbral_alerta_voz: int | None = Field(
        default=None,
        description="Umbral sugerido para reproducir audio pregrabado en Flutter (5, 3 o 1 min).",
    )


class FichaBusEnVivoRespuesta(BaseModel):
    """Ficha completa de un bus en vivo para el pasajero (tarifa, empresa, trazado, paradas y ETA)."""

    viaje: ViajeBusActivoRespuesta
    ruta_id: str
    nombre_ruta: str
    origen: str
    destino: str
    tarifa_cop: int
    nombre_empresa: str
    usa_paradas: bool
    paradas: list[ParadaBusDTO]
    geometria_vigente: dict[str, Any]
    tiene_desvio_activo: bool
    motivo_desvio: str | None = None
    eta: ETARespuesta
