"""Casos de uso 2.1: Administración de flota de buses para Dashboard de Empresa."""

from dataclasses import dataclass
from typing import Any

from compartido.dominio.excepciones import (
    ErrorAutorizacion,
    ErrorConflicto,
    ErrorNoEncontrado,
    ErrorValidacion,
)
from servicios.flota_bus_gtfs.dominio.entidades import (
    ConductorBus,
    DesvioRuta,
    ParadaBus,
    RutaBus,
    TurnoHorario,
    ViajeBusActivo,
    ahora_utc,
)
from servicios.flota_bus_gtfs.dominio.puertos import (
    PuertoPublicadorTiempoReal,
    PuertoRepositorioFlota,
)


def validar_geometria_linestring(geometria: dict[str, Any]) -> None:
    """Valida que la geometría sea un GeoJSON LineString válido con al menos 2 puntos."""
    if not isinstance(geometria, dict) or geometria.get("type") != "LineString":
        raise ErrorValidacion(
            "La geometría de la ruta debe ser un GeoJSON de tipo 'LineString'.",
            codigo="GEOMETRIA_INVALIDA",
        )
    coords = geometria.get("coordinates")
    if not isinstance(coords, list) or len(coords) < 2:
        raise ErrorValidacion(
            "Un trazado LineString debe contener al menos 2 pares de coordenadas [longitud, latitud].",
            codigo="GEOMETRIA_INSUFICIENTE",
        )


@dataclass(frozen=True)
class ResumenTableroFlota:
    """Métricas en vivo del dashboard de empresa (activos vs. totales y viajes en curso)."""

    empresa_id: str
    total_conductores: int
    conductores_habilitados: int
    conductores_en_ruta: int
    viajes_activos: list[ViajeBusActivo]


class GestionarConductoresFlota:
    """CRUD de conductores de bus y asignación de turnos horarios por empresa."""

    def __init__(self, repo_flota: PuertoRepositorioFlota) -> None:
        self._repo = repo_flota

    async def crear(
        self,
        empresa_id: str,
        cedula: str,
        nombre: str,
        horarios_turno: list[TurnoHorario],
        ruta_habitual_id: str | None = None,
    ) -> ConductorBus:
        cedula_limpia = cedula.strip()
        if not cedula_limpia:
            raise ErrorValidacion("La cédula del conductor es obligatoria.")

        existente = await self._repo.buscar_conductor_por_cedula(empresa_id, cedula_limpia)
        if existente is not None:
            raise ErrorConflicto(
                f"Ya existe un conductor con la cédula '{cedula_limpia}' en esta empresa.",
                codigo="CONDUCTOR_BUS_DUPLICADO",
            )

        conductor = ConductorBus(
            empresa_id=empresa_id,
            cedula=cedula_limpia,
            nombre=nombre.strip(),
            horarios_turno=horarios_turno,
            ruta_habitual_id=ruta_habitual_id,
            activo=True,
        )
        return await self._repo.crear_conductor(conductor)

    async def actualizar(
        self,
        empresa_id: str,
        conductor_id: str,
        nombre: str | None = None,
        horarios_turno: list[TurnoHorario] | None = None,
        ruta_habitual_id: str | None = None,
        activo: bool | None = None,
        quitar_ruta_habitual: bool = False,
    ) -> ConductorBus:
        conductor = await self._repo.buscar_conductor_por_id(conductor_id)
        if conductor is None or conductor.empresa_id != empresa_id:
            raise ErrorNoEncontrado("Conductor de bus no encontrado en esta empresa.")

        if nombre is not None:
            conductor.nombre = nombre.strip()
        if horarios_turno is not None:
            conductor.horarios_turno = horarios_turno
        if quitar_ruta_habitual:
            conductor.ruta_habitual_id = None
        elif ruta_habitual_id is not None:
            conductor.ruta_habitual_id = ruta_habitual_id
        if activo is not None:
            conductor.activo = activo
        conductor.actualizado_en = ahora_utc()
        return await self._repo.actualizar_conductor(conductor)

    async def listar(self, empresa_id: str) -> list[ConductorBus]:
        return await self._repo.listar_conductores_empresa(empresa_id)

    async def desactivar(self, empresa_id: str, conductor_id: str) -> ConductorBus:
        return await self.actualizar(empresa_id=empresa_id, conductor_id=conductor_id, activo=False)


class GestionarRutasFlota:
    """CRUD de rutas habituales, configuración opcional de paradas y activación de desvíos."""

    def __init__(
        self,
        repo_flota: PuertoRepositorioFlota,
        publicador: PuertoPublicadorTiempoReal,
    ) -> None:
        self._repo = repo_flota
        self._publicador = publicador

    async def crear(
        self,
        empresa_id: str,
        nombre: str,
        origen: str,
        destino: str,
        tarifa_cop: int,
        geometria: dict[str, Any],
        duracion_estimada_min: int,
        usa_paradas: bool = False,
        paradas: list[ParadaBus] | None = None,
        conductores_asignados: list[str] | None = None,
    ) -> RutaBus:
        validar_geometria_linestring(geometria)
        if tarifa_cop < 0:
            raise ErrorValidacion("La tarifa en COP no puede ser negativa.")
        if duracion_estimada_min <= 0:
            raise ErrorValidacion("La duración estimada de la ruta debe ser mayor a 0 minutos.")

        ruta = RutaBus(
            empresa_id=empresa_id,
            nombre=nombre.strip(),
            origen=origen.strip(),
            destino=destino.strip(),
            tarifa_cop=tarifa_cop,
            geometria=geometria,
            duracion_estimada_min=duracion_estimada_min,
            usa_paradas=usa_paradas,
            paradas=paradas or [],
            conductores_asignados=conductores_asignados or [],
            activa=True,
        )
        return await self._repo.crear_ruta(ruta)

    async def actualizar(
        self,
        empresa_id: str,
        ruta_id: str,
        nombre: str | None = None,
        origen: str | None = None,
        destino: str | None = None,
        tarifa_cop: int | None = None,
        geometria: dict[str, Any] | None = None,
        duracion_estimada_min: int | None = None,
        usa_paradas: bool | None = None,
        paradas: list[ParadaBus] | None = None,
        conductores_asignados: list[str] | None = None,
        activa: bool | None = None,
    ) -> RutaBus:
        ruta = await self._repo.buscar_ruta_por_id(ruta_id)
        if ruta is None or ruta.empresa_id != empresa_id:
            raise ErrorNoEncontrado("Ruta no encontrada en esta empresa.")

        if geometria is not None:
            validar_geometria_linestring(geometria)
            ruta.geometria = geometria
        if nombre is not None:
            ruta.nombre = nombre.strip()
        if origen is not None:
            ruta.origen = origen.strip()
        if destino is not None:
            ruta.destino = destino.strip()
        if tarifa_cop is not None:
            if tarifa_cop < 0:
                raise ErrorValidacion("La tarifa en COP no puede ser negativa.")
            ruta.tarifa_cop = tarifa_cop
        if duracion_estimada_min is not None:
            if duracion_estimada_min <= 0:
                raise ErrorValidacion("La duración estimada debe ser mayor a 0 minutos.")
            ruta.duracion_estimada_min = duracion_estimada_min
        if usa_paradas is not None:
            ruta.usa_paradas = usa_paradas
        if paradas is not None:
            ruta.paradas = paradas
        if conductores_asignados is not None:
            ruta.conductores_asignados = conductores_asignados
        if activa is not None:
            ruta.activa = activa
        ruta.actualizada_en = ahora_utc()
        return await self._repo.actualizar_ruta(ruta)

    async def configurar_desvio(
        self,
        empresa_id: str,
        ruta_id: str,
        activo: bool,
        motivo: str = "",
        geometria: dict[str, Any] | None = None,
        paradas_alternas: list[ParadaBus] | None = None,
    ) -> RutaBus:
        ruta = await self._repo.buscar_ruta_por_id(ruta_id)
        if ruta is None or ruta.empresa_id != empresa_id:
            raise ErrorNoEncontrado("Ruta no encontrada en esta empresa.")

        if activo:
            if geometria is None:
                raise ErrorValidacion("Debe proporcionar el nuevo trazado GeoJSON para activar el desvío.")
            validar_geometria_linestring(geometria)
            if not motivo.strip():
                raise ErrorValidacion("Debe indicar el motivo del desvío temporal.")
            ruta.desvio_activo = DesvioRuta(
                motivo=motivo.strip(),
                geometria=geometria,
                paradas_alternas=paradas_alternas or [],
                activo=True,
                actualizado_en=ahora_utc(),
            )
        else:
            ruta.desvio_activo = None

        ruta.actualizada_en = ahora_utc()
        ruta = await self._repo.actualizar_ruta(ruta)

        await self._publicador.publicar_evento_ruta(
            ruta_id=ruta.id,
            empresa_id=ruta.empresa_id,
            evento={
                "tipo": "desvio_actualizado",
                "ruta_id": ruta.id,
                "desvio_activo": activo,
                "motivo": motivo.strip() if activo else None,
                "geometria_vigente": ruta.geometria_vigente(),
                "actualizado_en": ruta.actualizada_en.isoformat(),
            },
        )
        return ruta

    async def listar(self, empresa_id: str) -> list[RutaBus]:
        return await self._repo.listar_rutas_empresa(empresa_id)


class ObtenerTableroFlotaEmpresa:
    """Obtiene el conteo de conductores activos vs. totales y sus viajes en curso."""

    def __init__(self, repo_flota: PuertoRepositorioFlota) -> None:
        self._repo = repo_flota

    async def ejecutar(self, empresa_id: str) -> ResumenTableroFlota:
        if not empresa_id:
            raise ErrorAutorizacion("La cuenta no está vinculada a ninguna empresa.")

        conductores = await self._repo.listar_conductores_empresa(empresa_id)
        viajes = await self._repo.listar_viajes_activos_empresa(empresa_id)
        conductores_en_ruta = len({v.conductor_id for v in viajes})

        return ResumenTableroFlota(
            empresa_id=empresa_id,
            total_conductores=len(conductores),
            conductores_habilitados=sum(1 for c in conductores if c.activo),
            conductores_en_ruta=conductores_en_ruta,
            viajes_activos=viajes,
        )
