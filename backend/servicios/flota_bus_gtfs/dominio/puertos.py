"""Puertos hexagonales de salida del microservicio de Flota de Buses y GTFS-RT (Módulo 02)."""

from abc import ABC, abstractmethod
from collections.abc import AsyncIterator
from dataclasses import dataclass
from typing import Any

from servicios.flota_bus_gtfs.dominio.entidades import (
    ConductorBus,
    RutaBus,
    ViajeBusActivo,
)


@dataclass(frozen=True)
class ResultadoCalculoETA:
    """Resultado de ruteo Open Source (OSRM/Valhalla) entre un bus y el punto del pasajero."""

    distancia_metros: float
    duracion_segundos: float
    eta_minutos: float
    motor_utilizado: str  # osrm | valhalla | fallback_haversine
    umbral_alerta_voz: int | None = None  # 5, 3 o 1 minuto según regla de alertas


class PuertoRepositorioFlota(ABC):
    """Puerto de persistencia para `conductores_bus`, `rutas_bus` y `viajes_bus_activos`."""

    # --- Conductores ---
    @abstractmethod
    async def crear_conductor(self, conductor: ConductorBus) -> ConductorBus:
        """Persiste un nuevo conductor de bus."""

    @abstractmethod
    async def actualizar_conductor(self, conductor: ConductorBus) -> ConductorBus:
        """Actualiza datos, horarios o estado de un conductor."""

    @abstractmethod
    async def buscar_conductor_por_id(self, conductor_id: str) -> ConductorBus | None:
        """Busca un conductor por su ID."""

    @abstractmethod
    async def buscar_conductor_por_cedula(
        self,
        empresa_id: str,
        cedula: str,
    ) -> ConductorBus | None:
        """Busca un conductor por empresa y cédula."""

    @abstractmethod
    async def listar_conductores_empresa(self, empresa_id: str) -> list[ConductorBus]:
        """Lista todos los conductores registrados en una empresa."""

    # --- Rutas ---
    @abstractmethod
    async def crear_ruta(self, ruta: RutaBus) -> RutaBus:
        """Crea una ruta de bus con su trazado GeoJSON."""

    @abstractmethod
    async def actualizar_ruta(self, ruta: RutaBus) -> RutaBus:
        """Actualiza una ruta (incluyendo desvíos o paradas)."""

    @abstractmethod
    async def buscar_ruta_por_id(self, ruta_id: str) -> RutaBus | None:
        """Obtiene una ruta por su ID."""

    @abstractmethod
    async def listar_rutas_empresa(self, empresa_id: str) -> list[RutaBus]:
        """Lista las rutas configuradas por una empresa."""

    @abstractmethod
    async def buscar_rutas_por_destino(
        self,
        lat_destino: float,
        lon_destino: float,
        radio_metros: float = 800.0,
        texto_destino: str | None = None,
    ) -> list[RutaBus]:
        """Busca rutas activas que pasen cerca del destino usando índice `2dsphere`."""

    # --- Viajes activos ---
    @abstractmethod
    async def crear_viaje(self, viaje: ViajeBusActivo) -> ViajeBusActivo:
        """Crea un viaje activo de bus."""

    @abstractmethod
    async def actualizar_viaje(self, viaje: ViajeBusActivo) -> ViajeBusActivo:
        """Actualiza ubicación o estado de un viaje."""

    @abstractmethod
    async def buscar_viaje_por_id(self, viaje_id: str) -> ViajeBusActivo | None:
        """Busca un viaje por su ID."""

    @abstractmethod
    async def buscar_viaje_activo_por_conductor(self, conductor_id: str) -> ViajeBusActivo | None:
        """Retorna el viaje en curso de un conductor si existe."""

    @abstractmethod
    async def listar_viajes_activos_empresa(self, empresa_id: str) -> list[ViajeBusActivo]:
        """Lista los viajes en curso de una empresa."""

    @abstractmethod
    async def listar_viajes_activos_por_rutas(self, ruta_ids: list[str]) -> list[ViajeBusActivo]:
        """Lista los viajes en curso pertenecientes a un conjunto de rutas."""

    @abstractmethod
    async def listar_todos_viajes_activos(self) -> list[ViajeBusActivo]:
        """Lista todos los viajes en curso en la plataforma (para feed GTFS-RT)."""

    @abstractmethod
    async def obtener_nombre_empresa(self, empresa_id: str) -> str:
        """Obtiene la razón social de la empresa desde `empresas` para enriquecer la ficha."""


class PuertoCalculoETA(ABC):
    """Puerto hexagonal para motor de ruteo Open Source (OSRM o Valhalla sobre OSM)."""

    @abstractmethod
    async def calcular_eta(
        self,
        lat_origen: float,
        lon_origen: float,
        lat_destino: float,
        lon_destino: float,
    ) -> ResultadoCalculoETA:
        """Calcula distancia y ETA en minutos entre la posición del bus y el pasajero."""


class PuertoPublicadorTiempoReal(ABC):
    """Puerto para publicación de telemetría/eventos vía Redis Pub/Sub y ventana de posiciones."""

    @abstractmethod
    async def publicar_posicion_bus(
        self,
        viaje: ViajeBusActivo,
        evento_gtfs_rt: dict[str, Any],
    ) -> None:
        """Publica la posición actualizada en canales `ruta:{ruta_id}` y `empresa:{empresa_id}`
        y guarda el punto en la ventana deslizante `posiciones:{viaje_bus_id}` (TTL 10 min).
        """

    @abstractmethod
    async def publicar_evento_ruta(self, ruta_id: str, empresa_id: str, evento: dict[str, Any]) -> None:
        """Publica eventos de cambio de ruta (ej. desvío activado o viaje finalizado)."""

    @abstractmethod
    def suscribir_canales(self, canales: list[str]) -> AsyncIterator[dict[str, Any]]:
        """Generador asíncrono que entrega mensajes en tiempo real desde los canales Redis."""


class PuertoExportadorGTFS(ABC):
    """Puerto para proyectar rutas y viajes activos a GTFS estático y GTFS-Realtime."""

    @abstractmethod
    def generar_gtfs_estatico(
        self,
        rutas: list[RutaBus],
        nombres_empresas: dict[str, str],
    ) -> dict[str, Any]:
        """Proyecta rutas y paradas de MongoDB al estándar GTFS estático."""

    @abstractmethod
    def generar_gtfs_realtime_vehiculos(
        self,
        viajes_activos: list[ViajeBusActivo],
    ) -> dict[str, Any]:
        """Genera un feed GTFS-Realtime `VehiclePositions` con los buses en curso."""

    @abstractmethod
    def serializar_posicion_vehiculo_gtfs_rt(self, viaje: ViajeBusActivo) -> dict[str, Any]:
        """Serializa un único viaje activo al formato de entidad GTFS-RT `VehiclePosition`."""
