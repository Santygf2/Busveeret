"""Entidades y reglas de negocio del dominio de Flota de Buses y GTFS-RT (Módulo 02)."""

from dataclasses import dataclass, field
from datetime import UTC, date, datetime, time, timedelta
import math
from typing import Any
import uuid
from zoneinfo import ZoneInfo

from compartido.dominio.excepciones import ErrorValidacion

# Las empresas escriben los turnos en hora de Colombia, no en UTC.
ZONA_HORARIA_COLOMBIA = ZoneInfo("America/Bogota")


def ahora_utc() -> datetime:
    """Retorna la fecha y hora actual en UTC."""
    return datetime.now(UTC)


def en_hora_colombia(momento: datetime) -> datetime:
    """Convierte un instante a hora de Colombia. Un `datetime` sin zona se interpreta como UTC."""
    if momento.tzinfo is None:
        momento = momento.replace(tzinfo=UTC)
    return momento.astimezone(ZONA_HORARIA_COLOMBIA)


def nuevo_id() -> str:
    """Genera un identificador único UUID4."""
    return str(uuid.uuid4())


def distancia_haversine_metros(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Calcula la distancia geodésica en metros entre dos coordenadas WGS84."""
    radio_tierra_m = 6_371_000.0
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    d_phi = math.radians(lat2 - lat1)
    d_lambda = math.radians(lon2 - lon1)
    a = (
        math.sin(d_phi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(d_lambda / 2.0) ** 2
    )
    return 2.0 * radio_tierra_m * math.atan2(math.sqrt(a), math.sqrt(1.0 - a))


def _parsear_hora(texto_hora: str) -> time:
    """Convierte 'HH:MM' a objeto `time` validando formato."""
    partes = texto_hora.strip().split(":")
    if len(partes) != 2:
        raise ErrorValidacion(
            f"Formato de hora inválido '{texto_hora}'. Use 'HH:MM' (24 horas).",
            codigo="HORA_INVALIDA",
        )
    try:
        hora = int(partes[0])
        minuto = int(partes[1])
        return time(hour=hora, minute=minuto)
    except ValueError as exc:
        raise ErrorValidacion(
            f"Hora fuera de rango '{texto_hora}'. Use formato 'HH:MM'.",
            codigo="HORA_INVALIDA",
        ) from exc


@dataclass(frozen=True)
class TurnoHorario:
    """Ventana horaria de trabajo asignada a un conductor de bus."""

    hora_inicio: str  # "HH:MM"
    hora_fin: str  # "HH:MM"
    dia_semana: int | None = None  # 0=lunes .. 6=domingo; None = todos los días

    def __post_init__(self) -> None:
        _parsear_hora(self.hora_inicio)
        _parsear_hora(self.hora_fin)
        if self.dia_semana is not None and not (0 <= self.dia_semana <= 6):
            raise ErrorValidacion(
                "El día de la semana debe estar entre 0 (lunes) y 6 (domingo).",
                codigo="DIA_SEMANA_INVALIDO",
            )

    def aplica_en(self, fecha: date) -> bool:
        """Indica si el turno comienza en la fecha dada (calendario de Colombia)."""
        return self.dia_semana is None or self.dia_semana == fecha.weekday()

    def calcular_ventana(self, fecha: date) -> tuple[datetime, datetime]:
        """Construye el inicio y el fin, en hora de Colombia, del turno que comienza en `fecha`.

        Si la hora de fin no es posterior a la de inicio, el turno termina al día siguiente.
        """
        inicio = datetime.combine(fecha, _parsear_hora(self.hora_inicio), ZONA_HORARIA_COLOMBIA)
        fin = datetime.combine(fecha, _parsear_hora(self.hora_fin), ZONA_HORARIA_COLOMBIA)
        if fin <= inicio:
            fin += timedelta(days=1)
        return inicio, fin


@dataclass(frozen=True)
class ResultadoValidacionTurno:
    """Resultado de validar si un conductor puede iniciar una ruta en el momento actual."""

    permitido: bool
    motivo: str
    fin_turno_en: datetime | None = None
    codigo_error: str | None = None


@dataclass
class ConductorBus:
    """Entidad de trabajador/conductor de bus vinculado a una empresa."""

    empresa_id: str
    cedula: str
    nombre: str
    horarios_turno: list[TurnoHorario] = field(default_factory=list)
    ruta_habitual_id: str | None = None
    activo: bool = True
    id: str = field(default_factory=nuevo_id)
    creado_en: datetime = field(default_factory=ahora_utc)
    actualizado_en: datetime = field(default_factory=ahora_utc)

    def evaluar_inicio_ruta(
        self,
        momento_actual: datetime,
        duracion_estimada_min: int,
        margen_anticipacion_min: int = 10,
    ) -> ResultadoValidacionTurno:
        """Valida las dos reglas estrictas del turno:
        1. Solo puede iniciar desde `margen_anticipacion_min` (10 min) antes del inicio del turno.
        2. `momento_actual + duracion_estimada_min` debe ser <= fin del turno.

        Los turnos se leen en hora de Colombia. Además del turno de hoy se revisan el que
        empezó ayer y cruza la medianoche, y el de mañana cuyo margen comienza esta noche.
        """
        if not self.activo:
            return ResultadoValidacionTurno(
                permitido=False,
                motivo="El conductor se encuentra inactivo.",
                codigo_error="CONDUCTOR_INACTIVO",
            )

        if not self.horarios_turno:
            return ResultadoValidacionTurno(
                permitido=False,
                motivo="El conductor no tiene turnos asignados por la empresa.",
                codigo_error="SIN_TURNO_ASIGNADO",
            )

        ahora = en_hora_colombia(momento_actual)
        hoy = ahora.date()
        margen = timedelta(minutes=margen_anticipacion_min)
        fin_estimado = ahora + timedelta(minutes=duracion_estimada_min)

        insuficiente: ResultadoValidacionTurno | None = None
        for fecha in (hoy - timedelta(days=1), hoy, hoy + timedelta(days=1)):
            for turno in self.horarios_turno:
                if not turno.aplica_en(fecha):
                    continue
                inicio_turno, fin_turno = turno.calcular_ventana(fecha)
                if not inicio_turno - margen <= ahora < fin_turno:
                    continue
                if fin_estimado <= fin_turno:
                    return ResultadoValidacionTurno(
                        permitido=True,
                        motivo="Inicio de ruta autorizado dentro del turno.",
                        fin_turno_en=fin_turno.astimezone(UTC),
                    )
                insuficiente = ResultadoValidacionTurno(
                    permitido=False,
                    motivo=(
                        f"No alcanzará a finalizar la ruta ({duracion_estimada_min} min) "
                        f"antes del fin de su turno ({turno.hora_fin})."
                    ),
                    fin_turno_en=fin_turno.astimezone(UTC),
                    codigo_error="TURNO_INSUFICIENTE_PARA_FINALIZAR",
                )
        if insuficiente is not None:
            return insuficiente

        turnos_de_hoy = sorted(
            (t for t in self.horarios_turno if t.aplica_en(hoy)),
            key=lambda t: t.calcular_ventana(hoy)[0],
        )
        if not turnos_de_hoy:
            return ResultadoValidacionTurno(
                permitido=False,
                motivo="El conductor no tiene turno programado para el día de hoy.",
                codigo_error="FUERA_DE_TURNO",
            )

        for turno in turnos_de_hoy:
            if ahora < turno.calcular_ventana(hoy)[0]:
                return ResultadoValidacionTurno(
                    permitido=False,
                    motivo=(
                        f"Aún no puede iniciar ruta. Su turno inicia a las {turno.hora_inicio} "
                        f"y el margen permitido es de {margen_anticipacion_min} minutos antes."
                    ),
                    codigo_error="FUERA_MARGEN_ANTICIPACION",
                )

        return ResultadoValidacionTurno(
            permitido=False,
            motivo=f"Su turno finalizó a las {turnos_de_hoy[-1].hora_fin}.",
            codigo_error="TURNO_FINALIZADO",
        )


@dataclass
class ParadaBus:
    """Paradero oficial configurado opcionalmente por una empresa en una ruta."""

    nombre: str
    latitud: float
    longitud: float
    orden: int
    referencia: str | None = None
    id: str = field(default_factory=nuevo_id)

    def a_geojson_point(self) -> dict[str, Any]:
        return {"type": "Point", "coordinates": [self.longitud, self.latitud]}


@dataclass
class DesvioRuta:
    """Desvío temporal por eventos o cierres viales sobre una ruta habitual."""

    motivo: str
    geometria: dict[str, Any]  # GeoJSON LineString
    paradas_alternas: list[ParadaBus] = field(default_factory=list)
    activo: bool = True
    actualizado_en: datetime = field(default_factory=ahora_utc)


@dataclass
class RutaBus:
    """Entidad de ruta de transporte público con geometría GeoJSON `2dsphere` y paradas opcionales."""

    empresa_id: str
    nombre: str
    origen: str
    destino: str
    tarifa_cop: int
    geometria: dict[str, Any]  # GeoJSON LineString {"type": "LineString", "coordinates": [[lon, lat], ...]}
    duracion_estimada_min: int
    usa_paradas: bool = False
    paradas: list[ParadaBus] = field(default_factory=list)
    desvio_activo: DesvioRuta | None = None
    conductores_asignados: list[str] = field(default_factory=list)
    activa: bool = True
    id: str = field(default_factory=nuevo_id)
    creada_en: datetime = field(default_factory=ahora_utc)
    actualizada_en: datetime = field(default_factory=ahora_utc)

    def geometria_vigente(self) -> dict[str, Any]:
        """Retorna el trazado del desvío activo si existe, o la geometría habitual."""
        if self.desvio_activo is not None and self.desvio_activo.activo:
            return self.desvio_activo.geometria
        return self.geometria

    def paradas_vigentes(self) -> list[ParadaBus]:
        """Retorna las paradas vigentes únicamente si la ruta tiene habilitado `usa_paradas`."""
        if not self.usa_paradas:
            return []
        if (
            self.desvio_activo is not None
            and self.desvio_activo.activo
            and self.desvio_activo.paradas_alternas
        ):
            return sorted(self.desvio_activo.paradas_alternas, key=lambda p: p.orden)
        return sorted(self.paradas, key=lambda p: p.orden)

    def distancia_minima_a_punto_metros(self, latitud: float, longitud: float) -> float:
        """Calcula la distancia mínima aproximada (en metros) entre un punto y los vértices de la ruta vigente."""
        coordenadas = self.geometria_vigente().get("coordinates", [])
        if not coordenadas:
            return float("inf")
        return min(
            distancia_haversine_metros(latitud, longitud, float(coord[1]), float(coord[0]))
            for coord in coordenadas
        )


@dataclass
class ViajeBusActivo:
    """Entidad de viaje en curso o finalizado de un bus con ubicación GeoJSON `2dsphere`."""

    ruta_id: str
    empresa_id: str
    conductor_id: str
    ubicacion_actual: dict[str, Any]  # GeoJSON Point {"type": "Point", "coordinates": [lon, lat]}
    fin_turno_en: datetime
    velocidad_kmh: float = 0.0
    rumbo_grados: float = 0.0
    estado: str = "en_curso"  # en_curso | finalizado
    id: str = field(default_factory=nuevo_id)
    iniciado_en: datetime = field(default_factory=ahora_utc)
    finalizado_en: datetime | None = None
    ultima_actualizacion: datetime = field(default_factory=ahora_utc)

    @property
    def longitud(self) -> float:
        return float(self.ubicacion_actual["coordinates"][0])

    @property
    def latitud(self) -> float:
        return float(self.ubicacion_actual["coordinates"][1])

    def actualizar_telemetria(
        self,
        latitud: float,
        longitud: float,
        velocidad_kmh: float,
        rumbo_grados: float,
        momento: datetime | None = None,
    ) -> None:
        """Actualiza la posición GPS, velocidad y rumbo del bus activo."""
        if self.estado != "en_curso":
            raise ErrorValidacion(
                "No se puede enviar telemetría a un viaje que ya fue finalizado.",
                codigo="VIAJE_NO_ACTIVO",
            )
        self.ubicacion_actual = {"type": "Point", "coordinates": [longitud, latitud]}
        self.velocidad_kmh = max(0.0, float(velocidad_kmh))
        self.rumbo_grados = float(rumbo_grados) % 360.0
        self.ultima_actualizacion = momento or ahora_utc()

    def finalizar(self, momento: datetime | None = None) -> None:
        """Marca el viaje como finalizado y detiene su difusión pública."""
        ahora = momento or ahora_utc()
        self.estado = "finalizado"
        self.finalizado_en = ahora
        self.ultima_actualizacion = ahora
