"""Casos de uso 2.2 y 2.3: Operación del Conductor de Bus (validación de turno, GPS GTFS-RT y cierre)."""

from datetime import datetime
from typing import Any

from compartido.dominio.excepciones import (
    ErrorAutorizacion,
    ErrorConflicto,
    ErrorNoEncontrado,
    ErrorValidacion,
)
from servicios.flota_bus_gtfs.dominio.entidades import ViajeBusActivo, ahora_utc
from servicios.flota_bus_gtfs.dominio.puertos import (
    PuertoExportadorGTFS,
    PuertoPublicadorTiempoReal,
    PuertoRepositorioFlota,
)


def validar_coordenadas(latitud: float, longitud: float) -> None:
    """Valida rangos WGS84 de latitud y longitud."""
    if not (-90.0 <= latitud <= 90.0) or not (-180.0 <= longitud <= 180.0):
        raise ErrorValidacion(
            "Las coordenadas GPS están fuera de rango válido WGS84.",
            codigo="COORDENADAS_INVALIDAS",
        )


class IniciarRutaConductorBus:
    """Valida margen de 10 min antes del turno y que alcance a terminar antes del fin de turno."""

    def __init__(
        self,
        repo_flota: PuertoRepositorioFlota,
        publicador: PuertoPublicadorTiempoReal,
        exportador_gtfs: PuertoExportadorGTFS,
    ) -> None:
        self._repo = repo_flota
        self._publicador = publicador
        self._exportador = exportador_gtfs

    async def ejecutar(
        self,
        conductor_id: str,
        empresa_id: str,
        ruta_id: str,
        latitud_inicial: float,
        longitud_inicial: float,
        momento_actual: datetime | None = None,
    ) -> ViajeBusActivo:
        validar_coordenadas(latitud_inicial, longitud_inicial)
        ahora = momento_actual or ahora_utc()

        conductor = await self._repo.buscar_conductor_por_id(conductor_id)
        if conductor is None or conductor.empresa_id != empresa_id:
            raise ErrorNoEncontrado(
                "Conductor de bus no encontrado para esta empresa.",
                codigo="CONDUCTOR_NO_ENCONTRADO",
            )

        ruta = await self._repo.buscar_ruta_por_id(ruta_id)
        if ruta is None or ruta.empresa_id != empresa_id or not ruta.activa:
            raise ErrorNoEncontrado(
                "La ruta seleccionada no existe o no está activa para esta empresa.",
                codigo="RUTA_NO_ENCONTRADA",
            )

        viaje_existente = await self._repo.buscar_viaje_activo_por_conductor(conductor.id)
        if viaje_existente is not None:
            raise ErrorConflicto(
                "Ya tienes una ruta en curso. Debes finalizarla antes de iniciar otra.",
                codigo="VIAJE_YA_EN_CURSO",
            )

        validacion = conductor.evaluar_inicio_ruta(
            momento_actual=ahora,
            duracion_estimada_min=ruta.duracion_estimada_min,
            margen_anticipacion_min=10,
        )
        if not validacion.permitido or validacion.fin_turno_en is None:
            raise ErrorAutorizacion(
                validacion.motivo,
                codigo=validacion.codigo_error or "INICIO_RUTA_BLOQUEADO",
            )

        viaje = ViajeBusActivo(
            ruta_id=ruta.id,
            empresa_id=empresa_id,
            conductor_id=conductor.id,
            ubicacion_actual={"type": "Point", "coordinates": [longitud_inicial, latitud_inicial]},
            fin_turno_en=validacion.fin_turno_en,
            estado="en_curso",
            iniciado_en=ahora,
            ultima_actualizacion=ahora,
        )
        viaje = await self._repo.crear_viaje(viaje)

        evento_gtfs = self._exportador.serializar_posicion_vehiculo_gtfs_rt(viaje)
        await self._publicador.publicar_posicion_bus(viaje=viaje, evento_gtfs_rt=evento_gtfs)
        return viaje


class RegistrarTelemetriaBus:
    """Recibe coordenadas GPS del bus activo, actualiza MongoDB y publica GTFS-RT vía Redis Pub/Sub."""

    def __init__(
        self,
        repo_flota: PuertoRepositorioFlota,
        publicador: PuertoPublicadorTiempoReal,
        exportador_gtfs: PuertoExportadorGTFS,
    ) -> None:
        self._repo = repo_flota
        self._publicador = publicador
        self._exportador = exportador_gtfs

    async def ejecutar(
        self,
        conductor_id: str,
        latitud: float,
        longitud: float,
        velocidad_kmh: float = 0.0,
        rumbo_grados: float = 0.0,
        momento: datetime | None = None,
    ) -> tuple[ViajeBusActivo, dict[str, Any]]:
        validar_coordenadas(latitud, longitud)

        viaje = await self._repo.buscar_viaje_activo_por_conductor(conductor_id)
        if viaje is None:
            raise ErrorNoEncontrado(
                "No tienes un viaje activo en curso para transmitir telemetría.",
                codigo="SIN_VIAJE_ACTIVO",
            )

        viaje.actualizar_telemetria(
            latitud=latitud,
            longitud=longitud,
            velocidad_kmh=velocidad_kmh,
            rumbo_grados=rumbo_grados,
            momento=momento,
        )
        viaje = await self._repo.actualizar_viaje(viaje)

        evento_gtfs = self._exportador.serializar_posicion_vehiculo_gtfs_rt(viaje)
        await self._publicador.publicar_posicion_bus(viaje=viaje, evento_gtfs_rt=evento_gtfs)
        return viaje, evento_gtfs


class FinalizarRutaConductorBus:
    """Finaliza la ruta en curso del conductor y detiene la difusión pública de ubicación."""

    def __init__(
        self,
        repo_flota: PuertoRepositorioFlota,
        publicador: PuertoPublicadorTiempoReal,
    ) -> None:
        self._repo = repo_flota
        self._publicador = publicador

    async def ejecutar(self, conductor_id: str) -> ViajeBusActivo:
        viaje = await self._repo.buscar_viaje_activo_por_conductor(conductor_id)
        if viaje is None:
            raise ErrorNoEncontrado(
                "No tienes un viaje activo para finalizar.",
                codigo="SIN_VIAJE_ACTIVO",
            )

        viaje.finalizar()
        viaje = await self._repo.actualizar_viaje(viaje)

        await self._publicador.publicar_evento_ruta(
            ruta_id=viaje.ruta_id,
            empresa_id=viaje.empresa_id,
            evento={
                "tipo": "viaje_finalizado",
                "viaje_id": viaje.id,
                "ruta_id": viaje.ruta_id,
                "conductor_id": viaje.conductor_id,
                "finalizado_en": viaje.finalizado_en.isoformat() if viaje.finalizado_en else None,
            },
        )
        return viaje
