"""Puertos hexagonales del Módulo 04 (Reportes Waze y Asistente IA de Transporte)."""

from abc import ABC, abstractmethod
from collections.abc import AsyncIterator
from datetime import datetime
from typing import Any

from servicios.reportes_chat_ia.dominio.entidades import (
    DURACION_MINIMA_PERMANENCIA_SEGUNDOS,
    RADIO_MAXIMO_PERMANENCIA_METROS,
    ConsultaTransporte,
    ContextoRutaParada,
    EstadoReporte,
    PuntoGPS,
    ReporteIncidente,
    RespuestaAsistente,
    ResultadoPermanenciaGPS,
)


class PuertoRepositorioReportes(ABC):
    """Puerto de persistencia para reportes colaborativos y consulta de contexto GTFS."""

    @abstractmethod
    async def crear_reporte(self, reporte: ReporteIncidente) -> ReporteIncidente:
        """Persiste un nuevo reporte de incidente."""

    @abstractmethod
    async def obtener_reporte_por_id(self, reporte_id: str) -> ReporteIncidente | None:
        """Obtiene un reporte por su identificador."""

    @abstractmethod
    async def actualizar_estado_reporte(
        self,
        reporte_id: str,
        nuevo_estado: EstadoReporte,
        motivo_resolucion: str | None = None,
        activado_en: datetime | None = None,
    ) -> ReporteIncidente | None:
        """Actualiza el estado de un reporte (activo, descartado o expirado)."""

    @abstractmethod
    async def listar_reportes_activos_ruta(self, ruta_id: str) -> list[ReporteIncidente]:
        """Lista los reportes activos visibles para una ruta de bus."""

    @abstractmethod
    async def listar_reportes_pendientes_viaje(self, viaje_bus_id: str) -> list[ReporteIncidente]:
        """Lista los reportes en estado `pendiente_validacion` de un viaje de bus."""

    @abstractmethod
    async def listar_reportes_activos_pasajero_viaje(
        self, viaje_bus_id: str
    ) -> list[ReporteIncidente]:
        """Lista los reportes activos de pasajeros sobre un viaje para evaluar expiración."""

    @abstractmethod
    async def buscar_rutas_y_paradas_cercanas(
        self,
        latitud: float | None,
        longitud: float | None,
        radio_metros: float = 2500.0,
        texto_consulta: str | None = None,
    ) -> list[ContextoRutaParada]:
        """Consulta rutas y paradas reales desde MongoDB/GTFS para contextualizar el Chat IA."""


class PuertoEvaluadorPermanenciaGPS(ABC):
    """Puerto para gestionar la ventana deslizante GPS en Redis y evaluar 5 min / 30 m."""

    @abstractmethod
    async def registrar_posicion_bus(self, viaje_bus_id: str, punto: PuntoGPS) -> None:
        """Agrega una muestra GPS a la ventana deslizante (`posiciones:{viaje_bus_id}`)."""

    @abstractmethod
    async def obtener_ventana_posiciones(self, viaje_bus_id: str) -> list[PuntoGPS]:
        """Retorna las muestras recientes del bus almacenadas en Redis."""

    @abstractmethod
    async def evaluar_permanencia(
        self,
        viaje_bus_id: str,
        punto_anclaje: PuntoGPS | None = None,
        duracion_minima_segundos: int = DURACION_MINIMA_PERMANENCIA_SEGUNDOS,
        radio_maximo_metros: float = RADIO_MAXIMO_PERMANENCIA_METROS,
    ) -> ResultadoPermanenciaGPS:
        """Evalúa si el bus cumple permanencia mínima de 5 min en radio <= 30 m."""


class PuertoAsistenteIA(ABC):
    """Puerto hexagonal que desacopla el proveedor LLM (Gemini hoy, Ollama/vLLM mañana)."""

    @property
    @abstractmethod
    def nombre_proveedor(self) -> str:
        """Identificador del adaptador activo (ej. `gemini`, `ollama_opensource`)."""

    @abstractmethod
    async def responder_consulta(self, consulta: ConsultaTransporte) -> RespuestaAsistente:
        """Genera una respuesta acotada al dominio de transporte con contexto real GTFS."""


class PuertoDifusorReportes(ABC):
    """Puerto para difundir alertas activas en tiempo real vía Redis Pub/Sub y WebSockets."""

    @abstractmethod
    async def publicar_alerta_ruta(self, ruta_id: str, evento: dict[str, Any]) -> None:
        """Difunde un incidente activo o expirado al canal de una ruta."""

    @abstractmethod
    async def publicar_alerta_empresa(self, empresa_id: str, evento: dict[str, Any]) -> None:
        """Difunde una anomalía del conductor al panel de su empresa."""

    @abstractmethod
    def suscribir_alertas_ruta(self, ruta_id: str) -> AsyncIterator[dict[str, Any]]:
        """Suscribe a las alertas en tiempo real de una ruta."""


class PuertoLimitadorTasa(ABC):
    """Puerto de rate limiting por usuario (ej. en Redis) para proteger consumo de tokens IA."""

    @abstractmethod
    async def verificar_y_consumir(self, usuario_id: str, limite_por_minuto: int) -> bool:
        """Retorna True si la solicitud está dentro del cupo por minuto; False si se excedió."""
