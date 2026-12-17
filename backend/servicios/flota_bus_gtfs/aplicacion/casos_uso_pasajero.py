"""Caso de uso 2.4: Búsqueda geoespacial (2dsphere) de buses por destino, ficha y cálculo de ETA."""

from dataclasses import dataclass
from typing import Any

from compartido.dominio.excepciones import ErrorNoEncontrado
from servicios.flota_bus_gtfs.aplicacion.casos_uso_conductor import validar_coordenadas
from servicios.flota_bus_gtfs.dominio.entidades import ParadaBus, RutaBus, ViajeBusActivo
from servicios.flota_bus_gtfs.dominio.puertos import (
    PuertoCalculoETA,
    PuertoExportadorGTFS,
    PuertoRepositorioFlota,
    ResultadoCalculoETA,
)


def determinar_umbral_alerta_voz(eta_minutos: float) -> int | None:
    """Determina el umbral de audio pregrabado (5, 3 o 1 min) según el ETA calculado."""
    if eta_minutos <= 1.0:
        return 1
    if eta_minutos <= 3.0:
        return 3
    if eta_minutos <= 5.0:
        return 5
    return None


@dataclass(frozen=True)
class FichaBusEnVivo:
    """Información completa de un bus activo para mostrar en el mapa y ficha del pasajero."""

    viaje: ViajeBusActivo
    ruta: RutaBus
    nombre_empresa: str
    geometria_vigente: dict[str, Any]
    paradas_vigentes: list[ParadaBus]
    tiene_desvio_activo: bool
    motivo_desvio: str | None
    eta: ResultadoCalculoETA


class BuscarBusesPorDestino:
    """Filtra rutas compatibles con el destino del pasajero (`2dsphere`) y calcula ETA de buses activos."""

    def __init__(
        self,
        repo_flota: PuertoRepositorioFlota,
        calculador_eta: PuertoCalculoETA,
    ) -> None:
        self._repo = repo_flota
        self._calculador_eta = calculador_eta

    async def ejecutar(
        self,
        lat_pasajero: float,
        lon_pasajero: float,
        lat_destino: float,
        lon_destino: float,
        radio_metros: float = 800.0,
        texto_destino: str | None = None,
    ) -> list[FichaBusEnVivo]:
        validar_coordenadas(lat_pasajero, lon_pasajero)
        validar_coordenadas(lat_destino, lon_destino)

        rutas = await self._repo.buscar_rutas_por_destino(
            lat_destino=lat_destino,
            lon_destino=lon_destino,
            radio_metros=radio_metros,
            texto_destino=texto_destino,
        )
        if not rutas:
            return []

        mapa_rutas = {r.id: r for r in rutas}
        viajes = await self._repo.listar_viajes_activos_por_rutas(list(mapa_rutas.keys()))
        if not viajes:
            return []

        cache_empresas: dict[str, str] = {}
        fichas: list[FichaBusEnVivo] = []

        for viaje in viajes:
            ruta = mapa_rutas[viaje.ruta_id]
            if viaje.empresa_id not in cache_empresas:
                cache_empresas[viaje.empresa_id] = await self._repo.obtener_nombre_empresa(
                    viaje.empresa_id
                )

            eta_base = await self._calculador_eta.calcular_eta(
                lat_origen=viaje.latitud,
                lon_origen=viaje.longitud,
                lat_destino=lat_pasajero,
                lon_destino=lon_pasajero,
            )
            eta = ResultadoCalculoETA(
                distancia_metros=eta_base.distancia_metros,
                duracion_segundos=eta_base.duracion_segundos,
                eta_minutos=eta_base.eta_minutos,
                motor_utilizado=eta_base.motor_utilizado,
                umbral_alerta_voz=determinar_umbral_alerta_voz(eta_base.eta_minutos),
            )
            desvio = ruta.desvio_activo if (ruta.desvio_activo and ruta.desvio_activo.activo) else None
            fichas.append(
                FichaBusEnVivo(
                    viaje=viaje,
                    ruta=ruta,
                    nombre_empresa=cache_empresas[viaje.empresa_id],
                    geometria_vigente=ruta.geometria_vigente(),
                    paradas_vigentes=ruta.paradas_vigentes(),
                    tiene_desvio_activo=desvio is not None,
                    motivo_desvio=desvio.motivo if desvio else None,
                    eta=eta,
                )
            )

        fichas.sort(key=lambda f: f.eta.eta_minutos)
        return fichas


class ObtenerFichaBusActivo:
    """Obtiene la ficha detallada de un bus seleccionado en el mapa con ETA hacia el pasajero."""

    def __init__(
        self,
        repo_flota: PuertoRepositorioFlota,
        calculador_eta: PuertoCalculoETA,
    ) -> None:
        self._repo = repo_flota
        self._calculador_eta = calculador_eta

    async def ejecutar(
        self,
        viaje_id: str,
        lat_pasajero: float,
        lon_pasajero: float,
    ) -> FichaBusEnVivo:
        validar_coordenadas(lat_pasajero, lon_pasajero)

        viaje = await self._repo.buscar_viaje_por_id(viaje_id)
        if viaje is None or viaje.estado != "en_curso":
            raise ErrorNoEncontrado(
                "El bus seleccionado ya no tiene un viaje activo.",
                codigo="VIAJE_NO_ENCONTRADO",
            )

        ruta = await self._repo.buscar_ruta_por_id(viaje.ruta_id)
        if ruta is None:
            raise ErrorNoEncontrado("Ruta asociada al bus no encontrada.")

        nombre_empresa = await self._repo.obtener_nombre_empresa(viaje.empresa_id)
        eta_base = await self._calculador_eta.calcular_eta(
            lat_origen=viaje.latitud,
            lon_origen=viaje.longitud,
            lat_destino=lat_pasajero,
            lon_destino=lon_pasajero,
        )
        eta = ResultadoCalculoETA(
            distancia_metros=eta_base.distancia_metros,
            duracion_segundos=eta_base.duracion_segundos,
            eta_minutos=eta_base.eta_minutos,
            motor_utilizado=eta_base.motor_utilizado,
            umbral_alerta_voz=determinar_umbral_alerta_voz(eta_base.eta_minutos),
        )
        desvio = ruta.desvio_activo if (ruta.desvio_activo and ruta.desvio_activo.activo) else None
        return FichaBusEnVivo(
            viaje=viaje,
            ruta=ruta,
            nombre_empresa=nombre_empresa,
            geometria_vigente=ruta.geometria_vigente(),
            paradas_vigentes=ruta.paradas_vigentes(),
            tiene_desvio_activo=desvio is not None,
            motivo_desvio=desvio.motivo if desvio else None,
            eta=eta,
        )


class ObtenerFeedsGTFS:
    """Genera proyecciones GTFS estático y GTFS-Realtime (`VehiclePositions`)."""

    def __init__(
        self,
        repo_flota: PuertoRepositorioFlota,
        exportador_gtfs: PuertoExportadorGTFS,
    ) -> None:
        self._repo = repo_flota
        self._exportador = exportador_gtfs

    async def obtener_gtfs_realtime(self) -> dict[str, Any]:
        viajes = await self._repo.listar_todos_viajes_activos()
        return self._exportador.generar_gtfs_realtime_vehiculos(viajes)

    async def obtener_gtfs_estatico_empresa(self, empresa_id: str) -> dict[str, Any]:
        rutas = await self._repo.listar_rutas_empresa(empresa_id)
        nombre = await self._repo.obtener_nombre_empresa(empresa_id)
        return self._exportador.generar_gtfs_estatico(rutas, {empresa_id: nombre})
