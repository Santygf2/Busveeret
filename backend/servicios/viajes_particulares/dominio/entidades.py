"""Entidades y reglas de dominio del Módulo 03 (Viajes Particulares y Mascotas)."""

from dataclasses import dataclass, field
from datetime import datetime, timezone
from enum import StrEnum
from typing import Any


class EspecieMascota(StrEnum):
    """Especies de mascotas soportadas en el MVP de Busveeret."""

    PERRO = "perro"
    GATO = "gato"
    OTRO = "otro"


class TamanoMascota(StrEnum):
    """Clasificación de tamaño de mascota para filtrado por política del conductor."""

    PEQUENO = "pequeno"
    MEDIANO = "mediano"
    GRANDE = "grande"


_ORDEN_TAMANO: dict[TamanoMascota, int] = {
    TamanoMascota.PEQUENO: 1,
    TamanoMascota.MEDIANO: 2,
    TamanoMascota.GRANDE: 3,
}


def orden_tamano_mascota(tamano: TamanoMascota) -> int:
    """Retorna el orden numérico del tamaño para comparaciones de tamaño máximo."""
    return _ORDEN_TAMANO[tamano]


class TipoVehiculoParticular(StrEnum):
    """Tipos de vehículos particulares permitidos."""

    CARRO = "carro"
    BUSETA = "buseta"
    CAMIONETA = "camioneta"


class TipoRutaParticular(StrEnum):
    """Modalidad de publicación de una ruta particular."""

    EN_CURSO = "en_curso"
    PROGRAMADA = "programada"


class EstadoRutaParticular(StrEnum):
    """Ciclo de vida de una ruta particular."""

    EN_CURSO = "en_curso"
    PROGRAMADA = "programada"
    FINALIZADA = "finalizada"
    CANCELADA = "cancelada"


class EstadoReservaParticular(StrEnum):
    """Ciclo de vida de una solicitud/reserva de cupos en un viaje particular."""

    PENDIENTE = "pendiente"
    ACEPTADA = "aceptada"
    RECHAZADA = "rechazada"
    CANCELADA = "cancelada"
    COMPLETADA = "completada"


@dataclass(frozen=True)
class PuntoCoordenada:
    """Coordenada geográfica WGS84 (latitud, longitud)."""

    latitud: float
    longitud: float


@dataclass
class Mascota:
    """Perfil de mascota del pasajero con carnet de vacunas obligatorio."""

    id: str
    usuario_id: str
    nombre: str
    especie: EspecieMascota
    raza: str
    tamano: TamanoMascota
    peso_kg: float
    url_carnet_vacunas: str
    clave_carnet_vacunas: str | None = None
    creado_en: datetime = field(default_factory=lambda: datetime.now(timezone.utc))


@dataclass
class PoliticaMascotas:
    """Reglas configuradas por el conductor particular sobre admisión de mascotas."""

    acepta_mascotas: bool = False
    especies_permitidas: list[EspecieMascota] = field(default_factory=list)
    tamano_maximo: TamanoMascota | None = None

    def admite_mascota(self, mascota: Mascota) -> bool:
        """Evalúa si una mascota cumple con la política de admisión del vehículo."""
        if not self.acepta_mascotas:
            return False
        if self.especies_permitidas and mascota.especie not in self.especies_permitidas:
            return False
        if self.tamano_maximo is not None:
            if orden_tamano_mascota(mascota.tamano) > orden_tamano_mascota(self.tamano_maximo):
                return False
        return True


@dataclass
class VehiculoParticular:
    """Vehículo registrado por un Conductor Particular aprobado."""

    id: str
    conductor_id: str
    placa: str
    tipo_vehiculo: TipoVehiculoParticular
    capacidad_total: int
    foto_url: str
    nombre_conductor: str
    foto_conductor_url: str | None = None
    estado_aprobacion: str = "aprobado"
    creado_en: datetime = field(default_factory=lambda: datetime.now(timezone.utc))


@dataclass
class RutaParticular:
    """Ruta en curso o programada publicada por un Conductor Particular."""

    id: str
    conductor_id: str
    vehiculo_id: str
    tipo: TipoRutaParticular
    origen_nombre: str
    destino_nombre: str
    hora_salida: datetime
    geometria: dict[str, Any]
    ubicacion_actual: dict[str, Any] | None
    precio_individual_cop: int
    capacidad_total: int
    cupos_disponibles: int
    politica_mascotas: PoliticaMascotas
    estado: EstadoRutaParticular
    placa_vehiculo: str
    tipo_vehiculo: str
    foto_vehiculo_url: str
    nombre_conductor: str
    foto_conductor_url: str | None = None
    creado_en: datetime = field(default_factory=lambda: datetime.now(timezone.utc))
    actualizado_en: datetime = field(default_factory=lambda: datetime.now(timezone.utc))


@dataclass
class ReservaParticular:
    """Solicitud o reserva de cupos realizada por un pasajero en una ruta particular."""

    id: str
    ruta_id: str
    conductor_id: str
    pasajero_id: str
    cantidad_personas: int
    lleva_mascota: bool
    mascota_id: str | None
    estado: EstadoReservaParticular
    nota_pasajero: str | None = None
    creado_en: datetime = field(default_factory=lambda: datetime.now(timezone.utc))
    actualizado_en: datetime = field(default_factory=lambda: datetime.now(timezone.utc))


@dataclass(frozen=True)
class ResultadoBusquedaParticular:
    """Ficha de vehículo particular compatible con la búsqueda del pasajero."""

    ruta: RutaParticular
    distancia_destino_metros: float
    eta_minutos: float | None
