"""Esquemas Pydantic HTTP en español para el Módulo 03 (Viajes Particulares)."""

from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field

from servicios.viajes_particulares.dominio.entidades import (
    EspecieMascota,
    EstadoReservaParticular,
    EstadoRutaParticular,
    Mascota,
    PoliticaMascotas,
    ReservaParticular,
    ResultadoBusquedaParticular,
    RutaParticular,
    TamanoMascota,
    TipoRutaParticular,
    TipoVehiculoParticular,
    VehiculoParticular,
)


class PuntoCoordenadaHTTP(BaseModel):
    """Coordenada geográfica latitud/longitud."""

    latitud: float = Field(..., ge=-90, le=90, examples=[6.2442])
    longitud: float = Field(..., ge=-180, le=180, examples=[-75.5812])


class PoliticaMascotasHTTP(BaseModel):
    """Política de admisión de mascotas en un vehículo particular."""

    acepta_mascotas: bool = Field(default=False, description="Indica si el vehículo admite mascotas.")
    especies_permitidas: list[EspecieMascota] = Field(
        default_factory=list,
        description="Lista de especies permitidas (vacía = cualquier especie si acepta mascotas).",
    )
    tamano_maximo: TamanoMascota | None = Field(
        default=None,
        description="Tamaño máximo admitido: pequeno, mediano o grande.",
    )

    def a_dominio(self) -> PoliticaMascotas:
        return PoliticaMascotas(
            acepta_mascotas=self.acepta_mascotas,
            especies_permitidas=list(self.especies_permitidas),
            tamano_maximo=self.tamano_maximo,
        )


class RespuestaMascota(BaseModel):
    """Detalle de una mascota registrada con carnet de vacunas."""

    id: str
    usuario_id: str
    nombre: str
    especie: EspecieMascota
    raza: str
    tamano: TamanoMascota
    peso_kg: float
    url_carnet_vacunas: str
    creado_en: datetime

    @classmethod
    def desde_entidad(cls, m: Mascota) -> "RespuestaMascota":
        return cls(
            id=m.id,
            usuario_id=m.usuario_id,
            nombre=m.nombre,
            especie=m.especie,
            raza=m.raza,
            tamano=m.tamano,
            peso_kg=m.peso_kg,
            url_carnet_vacunas=m.url_carnet_vacunas,
            creado_en=m.creado_en,
        )


class SolicitudRegistrarVehiculo(BaseModel):
    """Datos para registrar un vehículo de Conductor Particular."""

    placa: str = Field(..., min_length=5, max_length=10, examples=["KLM456"])
    tipo_vehiculo: TipoVehiculoParticular = Field(default=TipoVehiculoParticular.CARRO)
    capacidad_total: int = Field(..., ge=1, le=40, examples=[4])
    foto_url: str = Field(..., min_length=4, examples=["https://cdn.busveeret.co/vehiculos/klm456.jpg"])
    nombre_conductor: str = Field(..., min_length=2, max_length=120, examples=["Carlos Pérez"])
    foto_conductor_url: str | None = Field(default=None)


class RespuestaVehiculoParticular(BaseModel):
    """Detalle de un vehículo particular registrado."""

    id: str
    conductor_id: str
    placa: str
    tipo_vehiculo: TipoVehiculoParticular
    capacidad_total: int
    foto_url: str
    nombre_conductor: str
    foto_conductor_url: str | None
    estado_aprobacion: str
    creado_en: datetime

    @classmethod
    def desde_entidad(cls, v: VehiculoParticular) -> "RespuestaVehiculoParticular":
        return cls(
            id=v.id,
            conductor_id=v.conductor_id,
            placa=v.placa,
            tipo_vehiculo=v.tipo_vehiculo,
            capacidad_total=v.capacidad_total,
            foto_url=v.foto_url,
            nombre_conductor=v.nombre_conductor,
            foto_conductor_url=v.foto_conductor_url,
            estado_aprobacion=v.estado_aprobacion,
            creado_en=v.creado_en,
        )


class SolicitudPublicarRutaParticular(BaseModel):
    """Solicitud para publicar una ruta particular en curso o programada."""

    vehiculo_id: str
    tipo: TipoRutaParticular = Field(..., description="'en_curso' (inmediata) o 'programada' (futura).")
    origen_nombre: str = Field(..., min_length=2, max_length=150, examples=["Envigado Parque"])
    destino_nombre: str = Field(..., min_length=2, max_length=150, examples=["Centro Medellín"])
    coordenadas: list[PuntoCoordenadaHTTP] = Field(..., min_length=2)
    precio_individual_cop: int = Field(..., ge=0, examples=[6000])
    capacidad_ofrecida: int = Field(..., ge=1, le=40, examples=[3])
    politica_mascotas: PoliticaMascotasHTTP = Field(default_factory=PoliticaMascotasHTTP)
    hora_salida: datetime | None = Field(
        default=None,
        description="Obligatoria y futura cuando tipo='programada'.",
    )
    ubicacion_inicial: PuntoCoordenadaHTTP | None = Field(
        default=None,
        description="Ubicación GPS inicial cuando tipo='en_curso'.",
    )


class SolicitudActualizarUbicacion(BaseModel):
    """Reporte GPS en tiempo real del Conductor Particular."""

    latitud: float = Field(..., ge=-90, le=90)
    longitud: float = Field(..., ge=-180, le=180)


class RespuestaRutaParticular(BaseModel):
    """Representación de una ruta particular."""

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
    politica_mascotas: PoliticaMascotasHTTP
    estado: EstadoRutaParticular
    placa_vehiculo: str
    tipo_vehiculo: str
    foto_vehiculo_url: str
    nombre_conductor: str
    foto_conductor_url: str | None
    creado_en: datetime
    actualizado_en: datetime

    @classmethod
    def desde_entidad(cls, r: RutaParticular) -> "RespuestaRutaParticular":
        return cls(
            id=r.id,
            conductor_id=r.conductor_id,
            vehiculo_id=r.vehiculo_id,
            tipo=r.tipo,
            origen_nombre=r.origen_nombre,
            destino_nombre=r.destino_nombre,
            hora_salida=r.hora_salida,
            geometria=r.geometria,
            ubicacion_actual=r.ubicacion_actual,
            precio_individual_cop=r.precio_individual_cop,
            capacidad_total=r.capacidad_total,
            cupos_disponibles=r.cupos_disponibles,
            politica_mascotas=PoliticaMascotasHTTP(
                acepta_mascotas=r.politica_mascotas.acepta_mascotas,
                especies_permitidas=list(r.politica_mascotas.especies_permitidas),
                tamano_maximo=r.politica_mascotas.tamano_maximo,
            ),
            estado=r.estado,
            placa_vehiculo=r.placa_vehiculo,
            tipo_vehiculo=r.tipo_vehiculo,
            foto_vehiculo_url=r.foto_vehiculo_url,
            nombre_conductor=r.nombre_conductor,
            foto_conductor_url=r.foto_conductor_url,
            creado_en=r.creado_en,
            actualizado_en=r.actualizado_en,
        )


class RespuestaFichaParticularCompatible(BaseModel):
    """Ficha del vehículo particular compatible mostrada al pasajero."""

    ruta: RespuestaRutaParticular
    distancia_destino_metros: float
    eta_minutos: float | None

    @classmethod
    def desde_resultado(
        cls, resultado: ResultadoBusquedaParticular
    ) -> "RespuestaFichaParticularCompatible":
        return cls(
            ruta=RespuestaRutaParticular.desde_entidad(resultado.ruta),
            distancia_destino_metros=resultado.distancia_destino_metros,
            eta_minutos=resultado.eta_minutos,
        )


class SolicitudReservaParticularHTTP(BaseModel):
    """Solicitud de cupos enviada por un pasajero a una ruta particular."""

    ruta_id: str
    cantidad_personas: int = Field(default=1, ge=1, le=20)
    lleva_mascota: bool = Field(default=False)
    mascota_id: str | None = Field(default=None)
    nota_pasajero: str | None = Field(default=None, max_length=240)


class RespuestaReservaParticular(BaseModel):
    """Detalle de una reserva particular."""

    id: str
    ruta_id: str
    conductor_id: str
    pasajero_id: str
    cantidad_personas: int
    lleva_mascota: bool
    mascota_id: str | None
    estado: EstadoReservaParticular
    nota_pasajero: str | None
    creado_en: datetime
    actualizado_en: datetime

    @classmethod
    def desde_entidad(cls, r: ReservaParticular) -> "RespuestaReservaParticular":
        return cls(
            id=r.id,
            ruta_id=r.ruta_id,
            conductor_id=r.conductor_id,
            pasajero_id=r.pasajero_id,
            cantidad_personas=r.cantidad_personas,
            lleva_mascota=r.lleva_mascota,
            mascota_id=r.mascota_id,
            estado=r.estado,
            nota_pasajero=r.nota_pasajero,
            creado_en=r.creado_en,
            actualizado_en=r.actualizado_en,
        )


class RespuestaAccionReserva(BaseModel):
    """Respuesta tras aceptar, cancelar o registrar descenso con cupos actualizados."""

    reserva: RespuestaReservaParticular
    cupos_disponibles_ruta: int | None
