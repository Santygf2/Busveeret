"""Adaptador PostgreSQL/PostGIS con índices GIST para el Módulo 02."""

from datetime import datetime
from typing import Any

from compartido.infraestructura.persistencia import ConflictoUnicidad

from compartido.dominio.excepciones import ErrorConflicto
from servicios.flota_bus_gtfs.dominio.entidades import (
    ConductorBus,
    DesvioRuta,
    ParadaBus,
    RutaBus,
    TurnoHorario,
    ViajeBusActivo,
)
from servicios.flota_bus_gtfs.dominio.puertos import PuertoRepositorioFlota


class RepositorioFlotaPostgres(PuertoRepositorioFlota):
    """Implementación PostgreSQL/PostGIS de `PuertoRepositorioFlota`."""

    def __init__(self, base_datos: Any) -> None:
        self._db = base_datos
        self._conductores = base_datos["conductores_bus"]
        self._rutas = base_datos["rutas_bus"]
        self._viajes = base_datos["viajes_bus_activos"]
        self._empresas = base_datos["empresas"]

    # === Serialización Conductores ===

    @staticmethod
    def _conductor_a_doc(c: ConductorBus) -> dict[str, Any]:
        return {
            "id": c.id,
            "empresa_id": c.empresa_id,
            "cedula": c.cedula,
            "nombre": c.nombre,
            "horarios_turno": [
                {
                    "hora_inicio": t.hora_inicio,
                    "hora_fin": t.hora_fin,
                    "dia_semana": t.dia_semana,
                }
                for t in c.horarios_turno
            ],
            "ruta_habitual_id": c.ruta_habitual_id,
            "activo": c.activo,
            "creado_en": c.creado_en,
            "actualizado_en": c.actualizado_en,
        }

    @staticmethod
    def _doc_a_conductor(doc: dict[str, Any] | None) -> ConductorBus | None:
        if doc is None:
            return None
        return ConductorBus(
            id=str(doc["id"]),
            empresa_id=doc["empresa_id"],
            cedula=doc["cedula"],
            nombre=doc["nombre"],
            horarios_turno=[
                TurnoHorario(
                    hora_inicio=t["hora_inicio"],
                    hora_fin=t["hora_fin"],
                    dia_semana=t.get("dia_semana"),
                )
                for t in doc.get("horarios_turno", [])
            ],
            ruta_habitual_id=doc.get("ruta_habitual_id"),
            activo=bool(doc.get("activo", True)),
            creado_en=doc["creado_en"],
            actualizado_en=doc["actualizado_en"],
        )

    # === Serialización Rutas ===

    @staticmethod
    def _parada_a_doc(p: ParadaBus) -> dict[str, Any]:
        return {
            "id": p.id,
            "nombre": p.nombre,
            "latitud": p.latitud,
            "longitud": p.longitud,
            "orden": p.orden,
            "referencia": p.referencia,
            "ubicacion": p.a_geojson_point(),
        }

    @staticmethod
    def _doc_a_parada(d: dict[str, Any]) -> ParadaBus:
        return ParadaBus(
            id=str(d["id"]),
            nombre=d["nombre"],
            latitud=float(d["latitud"]),
            longitud=float(d["longitud"]),
            orden=int(d["orden"]),
            referencia=d.get("referencia"),
        )

    @classmethod
    def _ruta_a_doc(cls, r: RutaBus) -> dict[str, Any]:
        desvio_doc = None
        if r.desvio_activo is not None:
            desvio_doc = {
                "motivo": r.desvio_activo.motivo,
                "geometria": r.desvio_activo.geometria,
                "paradas_alternas": [
                    cls._parada_a_doc(p) for p in r.desvio_activo.paradas_alternas
                ],
                "activo": r.desvio_activo.activo,
                "actualizado_en": r.desvio_activo.actualizado_en,
            }
        return {
            "id": r.id,
            "empresa_id": r.empresa_id,
            "nombre": r.nombre,
            "origen": r.origen,
            "destino": r.destino,
            "tarifa_cop": r.tarifa_cop,
            "geometria": r.geometria,
            "duracion_estimada_min": r.duracion_estimada_min,
            "usa_paradas": r.usa_paradas,
            "paradas": [cls._parada_a_doc(p) for p in r.paradas],
            "desvio_activo": desvio_doc,
            "conductores_asignados": r.conductores_asignados,
            "activa": r.activa,
            "creada_en": r.creada_en,
            "actualizada_en": r.actualizada_en,
        }

    @classmethod
    def _doc_a_ruta(cls, doc: dict[str, Any] | None) -> RutaBus | None:
        if doc is None:
            return None
        desvio = None
        if doc.get("desvio_activo"):
            dv = doc["desvio_activo"]
            desvio = DesvioRuta(
                motivo=dv["motivo"],
                geometria=dv["geometria"],
                paradas_alternas=[
                    cls._doc_a_parada(p) for p in dv.get("paradas_alternas", [])
                ],
                activo=bool(dv.get("activo", True)),
                actualizado_en=(
                    datetime.fromisoformat(dv["actualizado_en"])
                    if isinstance(dv["actualizado_en"], str)
                    else dv["actualizado_en"]
                ),
            )
        return RutaBus(
            id=str(doc["id"]),
            empresa_id=doc["empresa_id"],
            nombre=doc["nombre"],
            origen=doc["origen"],
            destino=doc["destino"],
            tarifa_cop=int(doc["tarifa_cop"]),
            geometria=doc["geometria"],
            duracion_estimada_min=int(doc["duracion_estimada_min"]),
            usa_paradas=bool(doc.get("usa_paradas", False)),
            paradas=[cls._doc_a_parada(p) for p in doc.get("paradas", [])],
            desvio_activo=desvio,
            conductores_asignados=list(doc.get("conductores_asignados", [])),
            activa=bool(doc.get("activa", True)),
            creada_en=doc["creada_en"],
            actualizada_en=doc["actualizada_en"],
        )

    # === Serialización Viajes ===

    @staticmethod
    def _viaje_a_doc(v: ViajeBusActivo) -> dict[str, Any]:
        return {
            "id": v.id,
            "ruta_id": v.ruta_id,
            "empresa_id": v.empresa_id,
            "conductor_id": v.conductor_id,
            "ubicacion_actual": v.ubicacion_actual,
            "velocidad_kmh": v.velocidad_kmh,
            "rumbo_grados": v.rumbo_grados,
            "estado": v.estado,
            "iniciado_en": v.iniciado_en,
            "fin_turno_en": v.fin_turno_en,
            "finalizado_en": v.finalizado_en,
            "ultima_actualizacion": v.ultima_actualizacion,
        }

    @staticmethod
    def _doc_a_viaje(doc: dict[str, Any] | None) -> ViajeBusActivo | None:
        if doc is None:
            return None
        return ViajeBusActivo(
            id=str(doc["id"]),
            ruta_id=doc["ruta_id"],
            empresa_id=doc["empresa_id"],
            conductor_id=doc["conductor_id"],
            ubicacion_actual=doc["ubicacion_actual"],
            velocidad_kmh=float(doc.get("velocidad_kmh", 0.0)),
            rumbo_grados=float(doc.get("rumbo_grados", 0.0)),
            estado=doc["estado"],
            iniciado_en=doc["iniciado_en"],
            fin_turno_en=doc["fin_turno_en"],
            finalizado_en=doc.get("finalizado_en"),
            ultima_actualizacion=doc["ultima_actualizacion"],
        )

    # === Operaciones Conductores ===

    async def crear_conductor(self, conductor: ConductorBus) -> ConductorBus:
        try:
            await self._conductores.insertar(self._conductor_a_doc(conductor))
        except ConflictoUnicidad as exc:
            raise ErrorConflicto(
                "Ya existe un conductor con esa cédula en la empresa.",
                codigo="CONDUCTOR_BUS_DUPLICADO",
            ) from exc
        return conductor

    async def actualizar_conductor(self, conductor: ConductorBus) -> ConductorBus:
        await self._conductores.actualizar(
            {"id": conductor.id}, self._conductor_a_doc(conductor)
        )
        return conductor

    async def buscar_conductor_por_id(self, conductor_id: str) -> ConductorBus | None:
        return self._doc_a_conductor(
            await self._conductores.obtener({"id": conductor_id})
        )

    async def buscar_conductor_por_cedula(
        self,
        empresa_id: str,
        cedula: str,
    ) -> ConductorBus | None:
        doc = await self._conductores.obtener(
            {"empresa_id": empresa_id, "cedula": cedula.strip()}
        )
        return self._doc_a_conductor(doc)

    async def listar_conductores_empresa(self, empresa_id: str) -> list[ConductorBus]:
        docs = await self._conductores.listar(
            {"empresa_id": empresa_id}, limite=500, orden="creado_en"
        )
        return [c for doc in docs if (c := self._doc_a_conductor(doc)) is not None]

    # === Operaciones Rutas ===

    async def crear_ruta(self, ruta: RutaBus) -> RutaBus:
        await self._rutas.insertar(self._ruta_a_doc(ruta))
        return ruta

    async def actualizar_ruta(self, ruta: RutaBus) -> RutaBus:
        await self._rutas.actualizar({"id": ruta.id}, self._ruta_a_doc(ruta))
        return ruta

    async def buscar_ruta_por_id(self, ruta_id: str) -> RutaBus | None:
        return self._doc_a_ruta(await self._rutas.obtener({"id": ruta_id}))

    async def listar_rutas_empresa(self, empresa_id: str) -> list[RutaBus]:
        docs = await self._rutas.listar(
            {"empresa_id": empresa_id}, limite=500, orden="creada_en"
        )
        return [r for doc in docs if (r := self._doc_a_ruta(doc)) is not None]

    async def buscar_rutas_por_destino(
        self,
        lat_destino: float,
        lon_destino: float,
        radio_metros: float = 800.0,
        texto_destino: str | None = None,
    ) -> list[RutaBus]:
        docs = await self._rutas.cercanas(
            {"activa": True}, lat_destino, lon_destino, radio_metros, limite=200
        )
        if not docs and texto_destino and texto_destino.strip():
            docs = await self._rutas.listar(
                {"activa": True, "destino": ("contiene", texto_destino.strip())},
                limite=500,
            )
        return [ruta for doc in docs if (ruta := self._doc_a_ruta(doc)) is not None]

    # === Operaciones Viajes ===

    async def crear_viaje(self, viaje: ViajeBusActivo) -> ViajeBusActivo:
        await self._viajes.insertar(self._viaje_a_doc(viaje))
        return viaje

    async def actualizar_viaje(self, viaje: ViajeBusActivo) -> ViajeBusActivo:
        await self._viajes.actualizar({"id": viaje.id}, self._viaje_a_doc(viaje))
        return viaje

    async def buscar_viaje_por_id(self, viaje_id: str) -> ViajeBusActivo | None:
        return self._doc_a_viaje(await self._viajes.obtener({"id": viaje_id}))

    async def buscar_viaje_activo_por_conductor(
        self, conductor_id: str
    ) -> ViajeBusActivo | None:
        doc = await self._viajes.obtener(
            {"conductor_id": conductor_id, "estado": "en_curso"}
        )
        return self._doc_a_viaje(doc)

    async def listar_viajes_activos_empresa(
        self, empresa_id: str
    ) -> list[ViajeBusActivo]:
        docs = await self._viajes.listar(
            {"empresa_id": empresa_id, "estado": "en_curso"}, limite=500
        )
        return [v for doc in docs if (v := self._doc_a_viaje(doc)) is not None]

    async def listar_viajes_activos_por_rutas(
        self, ruta_ids: list[str]
    ) -> list[ViajeBusActivo]:
        if not ruta_ids:
            return []
        docs = await self._viajes.listar(
            {"ruta_id": ("en", ruta_ids), "estado": "en_curso"}, limite=500
        )
        return [v for doc in docs if (v := self._doc_a_viaje(doc)) is not None]

    async def listar_todos_viajes_activos(self) -> list[ViajeBusActivo]:
        docs = await self._viajes.listar({"estado": "en_curso"}, limite=1000)
        return [v for doc in docs if (v := self._doc_a_viaje(doc)) is not None]

    async def obtener_nombre_empresa(self, empresa_id: str) -> str:
        doc = await self._empresas.obtener({"id": empresa_id})
        if doc and doc.get("razon_social"):
            return str(doc["razon_social"])
        return "Empresa de Transporte"
