"""Entidades y reglas de dominio del Módulo 04 (Reportes Waze 5 min / 30 m y Chat IA)."""

import math
from dataclasses import dataclass, field
from datetime import datetime, timezone
from enum import StrEnum

DURACION_MINIMA_PERMANENCIA_SEGUNDOS = 300  # 5 minutos
RADIO_MAXIMO_PERMANENCIA_METROS = 30.0
RADIO_EXPIRACION_REANUDACION_METROS = 100.0


class OrigenReporte(StrEnum):
    """Actor que origina el reporte de incidente."""

    CONDUCTOR_BUS = "conductor_bus"
    PASAJERO = "pasajero"


class TipoIncidenteConductor(StrEnum):
    """Anomalías operativas reportadas por un Conductor de Bus."""

    TRANCON_FUERTE = "trancon_fuerte"
    ACCIDENTE = "accidente"
    FALLA_VEHICULO = "falla_vehiculo"


class TipoIncidentePasajero(StrEnum):
    """Incidentes colaborativos reportados por un Pasajero sobre un bus."""

    CHOQUE = "choque"
    FALLA_BUS = "falla_bus"
    BUS_PARADO = "bus_parado"


class EstadoReporte(StrEnum):
    """Ciclo de vida de un reporte colaborativo o de anomalía."""

    PENDIENTE_VALIDACION = "pendiente_validacion"
    ACTIVO = "activo"
    DESCARTADO = "descartado"
    EXPIRADO = "expirado"


@dataclass(frozen=True)
class PuntoGPS:
    """Muestra de posición GPS con marca de tiempo UTC."""

    latitud: float
    longitud: float
    registrado_en: datetime


@dataclass(frozen=True)
class ResultadoPermanenciaGPS:
    """Resultado de evaluar la regla espacio-temporal de 5 minutos en <= 30 metros."""

    cumple_permanencia: bool
    permanencia_segundos: float
    distancia_maxima_metros: float
    desplazamiento_excedido: bool
    motivo: str


@dataclass
class ReporteIncidente:
    """Reporte de anomalía de conductor o incidente colaborativo de pasajero."""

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
    motivo_resolucion: str | None = None
    creado_en: datetime = field(default_factory=lambda: datetime.now(timezone.utc))
    actualizado_en: datetime = field(default_factory=lambda: datetime.now(timezone.utc))
    activado_en: datetime | None = None


@dataclass(frozen=True)
class ContextoRutaParada:
    """Información real de ruta y parada cercana inyectada desde MongoDB/GTFS al asistente."""

    ruta_id: str
    nombre_ruta: str
    origen: str
    destino: str
    parada_cercana: str | None
    distancia_metros: float


@dataclass(frozen=True)
class ConsultaTransporte:
    """Entrada del dominio para el Asistente de IA de transporte."""

    usuario_id: str
    mensaje: str
    latitud: float | None = None
    longitud: float | None = None
    contexto_rutas_gtfs: list[ContextoRutaParada] = field(default_factory=list)


@dataclass(frozen=True)
class RespuestaAsistente:
    """Salida estandarizada de cualquier adaptador tras `PuertoAsistenteIA`."""

    respuesta: str
    es_dominio_transporte: bool
    proveedor: str
    paradas_recomendadas: list[ContextoRutaParada] = field(default_factory=list)


def distancia_haversine_metros(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Calcula la distancia geodésica en metros entre dos coordenadas WGS84."""
    radio_tierra_m = 6_371_000.0
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lon2 - lon1)
    a = (
        math.sin(dphi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda / 2.0) ** 2
    )
    c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(max(0.0, 1.0 - a)))
    return radio_tierra_m * c


def _asegurar_utc(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def evaluar_ventana_permanencia_gps(
    puntos: list[PuntoGPS],
    punto_anclaje: PuntoGPS | None = None,
    duracion_minima_segundos: int = DURACION_MINIMA_PERMANENCIA_SEGUNDOS,
    radio_maximo_metros: float = RADIO_MAXIMO_PERMANENCIA_METROS,
) -> ResultadoPermanenciaGPS:
    """Evalúa si un bus permaneció >= 5 min dentro de un radio <= 30 m (absorbiendo deriva GPS).

    - Si se proporciona `punto_anclaje` (reevaluación de un reporte pendiente), cualquier muestra
      posterior que supere `radio_maximo_metros` marca `desplazamiento_excedido=True` para descartar
      el reporte falso.
    - Si las muestras consecutivas más recientes permanecen dentro de `radio_maximo_metros` durante
      al menos `duracion_minima_segundos`, retorna `cumple_permanencia=True`.
    """
    if not puntos:
        return ResultadoPermanenciaGPS(
            cumple_permanencia=False,
            permanencia_segundos=0.0,
            distancia_maxima_metros=0.0,
            desplazamiento_excedido=False,
            motivo="Sin muestras GPS suficientes en la ventana deslizante.",
        )

    ordenados = sorted(puntos, key=lambda p: _asegurar_utc(p.registrado_en))

    if punto_anclaje is not None:
        t_ancla = _asegurar_utc(punto_anclaje.registrado_en)
        posteriores = [p for p in ordenados if _asegurar_utc(p.registrado_en) >= t_ancla]
        if posteriores:
            dist_max_post = max(
                distancia_haversine_metros(
                    punto_anclaje.latitud, punto_anclaje.longitud, p.latitud, p.longitud
                )
                for p in posteriores
            )
            if dist_max_post > radio_maximo_metros:
                return ResultadoPermanenciaGPS(
                    cumple_permanencia=False,
                    permanencia_segundos=0.0,
                    distancia_maxima_metros=round(dist_max_post, 2),
                    desplazamiento_excedido=True,
                    motivo=(
                        f"El bus se desplazó {dist_max_post:.1f} m (> {radio_maximo_metros:.0f} m) "
                        "desde el punto del reporte."
                    ),
                )

    referencia = punto_anclaje or ordenados[-1]
    t_ultimo = _asegurar_utc(ordenados[-1].registrado_en)
    t_inicio_estacionario = t_ultimo
    distancia_maxima = 0.0

    for muestra in reversed(ordenados):
        dist = distancia_haversine_metros(
            referencia.latitud, referencia.longitud, muestra.latitud, muestra.longitud
        )
        if dist <= radio_maximo_metros:
            t_inicio_estacionario = _asegurar_utc(muestra.registrado_en)
            if dist > distancia_maxima:
                distancia_maxima = dist
        else:
            break

    permanencia = max(0.0, (t_ultimo - t_inicio_estacionario).total_seconds())
    cumple = permanencia >= duracion_minima_segundos

    motivo = (
        f"Permanencia confirmada: {permanencia:.0f} s dentro de {distancia_maxima:.1f} m."
        if cumple
        else f"Permanencia parcial: {permanencia:.0f} s de {duracion_minima_segundos} s requeridos."
    )
    return ResultadoPermanenciaGPS(
        cumple_permanencia=cumple,
        permanencia_segundos=round(permanencia, 2),
        distancia_maxima_metros=round(distancia_maxima, 2),
        desplazamiento_excedido=False,
        motivo=motivo,
    )
