"""Puertos hexagonales del Módulo 03 (Viajes Particulares y Mascotas)."""

from abc import ABC, abstractmethod
from collections.abc import AsyncIterator
from typing import Any

from servicios.viajes_particulares.dominio.entidades import (
    EstadoReservaParticular,
    EstadoRutaParticular,
    Mascota,
    ReservaParticular,
    RutaParticular,
    TipoRutaParticular,
    VehiculoParticular,
)


class PuertoRepositorioMascotas(ABC):
    """Puerto de persistencia para las mascotas registradas por los pasajeros."""

    @abstractmethod
    async def crear_mascota(self, mascota: Mascota) -> Mascota:
        """Persiste una nueva mascota asociada a un pasajero."""

    @abstractmethod
    async def obtener_mascota_por_id(self, mascota_id: str) -> Mascota | None:
        """Obtiene una mascota por su identificador."""

    @abstractmethod
    async def listar_mascotas_por_usuario(self, usuario_id: str) -> list[Mascota]:
        """Lista todas las mascotas registradas por un pasajero."""

    @abstractmethod
    async def eliminar_mascota(self, mascota_id: str, usuario_id: str) -> bool:
        """Elimina una mascota perteneciente al pasajero indicado."""


class PuertoRepositorioParticulares(ABC):
    """Puerto de persistencia para vehículos, rutas y reservas particulares."""

    @abstractmethod
    async def obtener_estado_aprobacion_conductor(self, conductor_id: str) -> str | None:
        """Consulta el estado de aprobación SuperAdmin del conductor particular."""

    @abstractmethod
    async def guardar_vehiculo(self, vehiculo: VehiculoParticular) -> VehiculoParticular:
        """Registra un vehículo particular."""

    @abstractmethod
    async def obtener_vehiculo_por_id(self, vehiculo_id: str) -> VehiculoParticular | None:
        """Obtiene un vehículo particular por ID."""

    @abstractmethod
    async def listar_vehiculos_conductor(self, conductor_id: str) -> list[VehiculoParticular]:
        """Lista los vehículos registrados por un conductor particular."""

    @abstractmethod
    async def crear_ruta(self, ruta: RutaParticular) -> RutaParticular:
        """Publica una ruta particular (en curso o programada)."""

    @abstractmethod
    async def obtener_ruta_por_id(self, ruta_id: str) -> RutaParticular | None:
        """Obtiene una ruta particular por ID."""

    @abstractmethod
    async def listar_rutas_conductor(
        self, conductor_id: str, solo_activas: bool = False
    ) -> list[RutaParticular]:
        """Lista las rutas de un conductor particular."""

    @abstractmethod
    async def actualizar_ubicacion_ruta(
        self, ruta_id: str, conductor_id: str, latitud: float, longitud: float
    ) -> RutaParticular | None:
        """Actualiza la ubicación actual (`2dsphere`) de una ruta en curso."""

    @abstractmethod
    async def actualizar_estado_ruta(
        self, ruta_id: str, nuevo_estado: EstadoRutaParticular
    ) -> RutaParticular | None:
        """Actualiza el estado de una ruta particular."""

    @abstractmethod
    async def buscar_rutas_compatibles(
        self,
        destino_lat: float,
        destino_lon: float,
        radio_metros: float,
        cantidad_personas: int,
        tipo: TipoRutaParticular | None = None,
    ) -> list[tuple[RutaParticular, float]]:
        """Busca rutas activas con cupos suficientes cuya geometría pase cerca del destino."""

    @abstractmethod
    async def crear_reserva(self, reserva: ReservaParticular) -> ReservaParticular:
        """Registra una solicitud de cupos en estado pendiente."""

    @abstractmethod
    async def obtener_reserva_por_id(self, reserva_id: str) -> ReservaParticular | None:
        """Obtiene una reserva por ID."""

    @abstractmethod
    async def listar_reservas_por_ruta(self, ruta_id: str) -> list[ReservaParticular]:
        """Lista las reservas asociadas a una ruta."""

    @abstractmethod
    async def listar_reservas_por_pasajero(self, pasajero_id: str) -> list[ReservaParticular]:
        """Lista las reservas realizadas por un pasajero."""

    @abstractmethod
    async def descontar_cupos_atomico(
        self, ruta_id: str, cantidad_personas: int
    ) -> RutaParticular | None:
        """Descuenta atómicamente N cupos si `cupos_disponibles >= N` y la ruta está activa."""

    @abstractmethod
    async def liberar_cupos_atomico(
        self, ruta_id: str, cantidad_personas: int
    ) -> RutaParticular | None:
        """Libera atómicamente N cupos sin exceder `capacidad_total`."""

    @abstractmethod
    async def transicionar_estado_reserva_atomico(
        self,
        reserva_id: str,
        estados_esperados: list[EstadoReservaParticular],
        nuevo_estado: EstadoReservaParticular,
    ) -> ReservaParticular | None:
        """Cambia atómicamente el estado de una reserva solo si coincide con los estados esperados."""

    @abstractmethod
    async def cerrar_reservas_activas_de_ruta(self, ruta_id: str) -> int:
        """Marca como completadas/canceladas las reservas abiertas al finalizar una ruta."""


class PuertoNotificacionesTiempoReal(ABC):
    """Puerto para notificaciones en tiempo real vía Redis Pub/Sub y WebSockets."""

    @abstractmethod
    async def publicar_evento_ruta(self, ruta_id: str, evento: dict[str, Any]) -> None:
        """Publica un evento de telemetría o cupos en el canal de la ruta."""

    @abstractmethod
    async def publicar_evento_usuario(self, usuario_id: str, evento: dict[str, Any]) -> None:
        """Publica una notificación dirigida a un usuario (conductor o pasajero)."""

    @abstractmethod
    def suscribir_ruta(self, ruta_id: str) -> AsyncIterator[dict[str, Any]]:
        """Suscribe a eventos en tiempo real de una ruta particular."""

    @abstractmethod
    def suscribir_usuario(self, usuario_id: str) -> AsyncIterator[dict[str, Any]]:
        """Suscribe a notificaciones en tiempo real de un usuario."""
