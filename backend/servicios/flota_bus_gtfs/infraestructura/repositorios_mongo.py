"""Adaptador MongoDB (Motor async) con índices `2dsphere` para el Módulo 02."""

from typing import Any
from pymongo.errors import DuplicateKeyError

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


async def asegurar_indices_flota(base_datos: Any) -> None:
    """Crea índices únicos y geoespaciales `2dsphere` en MongoDB para `conductores_bus`,
    `rutas_bus` y `viajes_bus_activos`."""
    await base_datos["conductores_bus"].create_index(
        [("empresa_id", 1), ("cedula", 1)],
        unique=True,
        name="idx_conductores_bus_empresa_cedula_unico",
    )
    await base_datos["rutas_bus"].create_index(
        [("geometria", "2dsphere")],
        name="idx_rutas_bus_geometria_2dsphere",
    )
    await base_datos["rutas_bus"].create_index(
        "empresa_id",
        name="idx_rutas_bus_empresa_id",
    )
    await base_datos["viajes_bus_activos"].create_index(
        [("ubicacion_actual", "2dsphere")],
        name="idx_viajes_bus_ubicacion_2dsphere",
    )
    await base_datos["viajes_bus_activos"].create_index(
        [("empresa_id", 1), ("estado", 1)],
        name="idx_viajes_bus_empresa_estado",
    )
    await base_datos["viajes_bus_activos"].create_index(
        [("conductor_id", 1), ("estado", 1)],
        name="idx_viajes_bus_conductor_estado",
    )
    await base_datos["viajes_bus_activos"].create_index(
        [("ruta_id", 1), ("estado", 1)],
        name="idx_viajes_bus_ruta_estado",
    )


class RepositorioFlotaMongo(PuertoRepositorioFlota):
    """Implementación Motor/MongoDB de `PuertoRepositorioFlota`."""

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
            "_id": c.id,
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
            id=str(doc["_id"]),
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
                "paradas_alternas": [cls._parada_a_doc(p) for p in r.desvio_activo.paradas_alternas],
                "activo": r.desvio_activo.activo,
                "actualizado_en": r.desvio_activo.actualizado_en,
            }
        return {
            "_id": r.id,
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
                paradas_alternas=[cls._doc_a_parada(p) for p in dv.get("paradas_alternas", [])],
                activo=bool(dv.get("activo", True)),
                actualizado_en=dv["actualizado_en"],
            )
        return RutaBus(
            id=str(doc["_id"]),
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
            "_id": v.id,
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
            id=str(doc["_id"]),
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
            await self._conductores.insert_one(self._conductor_a_doc(conductor))
        except DuplicateKeyError as exc:
            raise ErrorConflicto(
                "Ya existe un conductor con esa cédula en la empresa.",
                codigo="CONDUCTOR_BUS_DUPLICADO",
            ) from exc
        return conductor

    async def actualizar_conductor(self, conductor: ConductorBus) -> ConductorBus:
        await self._conductores.replace_one({"_id": conductor.id}, self._conductor_a_doc(conductor))
        return conductor

    async def buscar_conductor_por_id(self, conductor_id: str) -> ConductorBus | None:
        return self._doc_a_conductor(await self._conductores.find_one({"_id": conductor_id}))

    async def buscar_conductor_por_cedula(
        self,
        empresa_id: str,
        cedula: str,
    ) -> ConductorBus | None:
        doc = await self._conductores.find_one({"empresa_id": empresa_id, "cedula": cedula.strip()})
        return self._doc_a_conductor(doc)

    async def listar_conductores_empresa(self, empresa_id: str) -> list[ConductorBus]:
        cursor = self._conductores.find({"empresa_id": empresa_id}).sort("creado_en", -1)
        docs = await cursor.to_list(length=500)
        return [c for doc in docs if (c := self._doc_a_conductor(doc)) is not None]

    # === Operaciones Rutas ===

    async def crear_ruta(self, ruta: RutaBus) -> RutaBus:
        await self._rutas.insert_one(self._ruta_a_doc(ruta))
        return ruta

    async def actualizar_ruta(self, ruta: RutaBus) -> RutaBus:
        await self._rutas.replace_one({"_id": ruta.id}, self._ruta_a_doc(ruta))
        return ruta

    async def buscar_ruta_por_id(self, ruta_id: str) -> RutaBus | None:
        return self._doc_a_ruta(await self._rutas.find_one({"_id": ruta_id}))

    async def listar_rutas_empresa(self, empresa_id: str) -> list[RutaBus]:
        cursor = self._rutas.find({"empresa_id": empresa_id}).sort("creada_en", -1)
        docs = await cursor.to_list(length=500)
        return [r for doc in docs if (r := self._doc_a_ruta(doc)) is not None]

    async def buscar_rutas_por_destino(
        self,
        lat_destino: float,
        lon_destino: float,
        radio_metros: float = 800.0,
        texto_destino: str | None = None,
    ) -> list[RutaBus]:
        """Consulta geoespacial `2dsphere` ($nearSphere) con respaldo geodésico para
        desvíos activos y entornos simulados (`mongomock`)."""
        rutas_encontradas: dict[str, RutaBus] = {}

        # 1. Consulta nativa MongoDB 2dsphere
        try:
            consulta_geo: dict[str, Any] = {
                "activa": True,
                "geometria": {
                    "$nearSphere": {
                        "$geometry": {
                            "type": "Point",
                            "coordinates": [lon_destino, lat_destino],
                        },
                        "$maxDistance": radio_metros,
                    }
                },
            }
            docs = await self._rutas.find(consulta_geo).to_list(length=200)
            for doc in docs:
                ruta = self._doc_a_ruta(doc)
                if ruta is not None:
                    rutas_encontradas[ruta.id] = ruta
        except Exception:
            # mongomock no implementa completamente $nearSphere sobre LineString; se resuelve abajo
            pass

        # 2. Evaluación sobre geometría vigente (incluye desvíos activos y compatibilidad mongomock)
        if not rutas_encontradas:
            docs_activas = await self._rutas.find({"activa": True}).to_list(length=500)
            for doc in docs_activas:
                ruta = self._doc_a_ruta(doc)
                if ruta is None:
                    continue
                if ruta.distancia_minima_a_punto_metros(lat_destino, lon_destino) <= radio_metros:
                    rutas_encontradas[ruta.id] = ruta
                elif texto_destino and texto_destino.strip().lower() in ruta.destino.lower():
                    rutas_encontradas[ruta.id] = ruta

        return list(rutas_encontradas.values())

    # === Operaciones Viajes ===

    async def crear_viaje(self, viaje: ViajeBusActivo) -> ViajeBusActivo:
        await self._viajes.insert_one(self._viaje_a_doc(viaje))
        return viaje

    async def actualizar_viaje(self, viaje: ViajeBusActivo) -> ViajeBusActivo:
        await self._viajes.replace_one({"_id": viaje.id}, self._viaje_a_doc(viaje))
        return viaje

    async def buscar_viaje_por_id(self, viaje_id: str) -> ViajeBusActivo | None:
        return self._doc_a_viaje(await self._viajes.find_one({"_id": viaje_id}))

    async def buscar_viaje_activo_por_conductor(self, conductor_id: str) -> ViajeBusActivo | None:
        doc = await self._viajes.find_one({"conductor_id": conductor_id, "estado": "en_curso"})
        return self._doc_a_viaje(doc)

    async def listar_viajes_activos_empresa(self, empresa_id: str) -> list[ViajeBusActivo]:
        cursor = self._viajes.find({"empresa_id": empresa_id, "estado": "en_curso"})
        docs = await cursor.to_list(length=500)
        return [v for doc in docs if (v := self._doc_a_viaje(doc)) is not None]

    async def listar_viajes_activos_por_rutas(self, ruta_ids: list[str]) -> list[ViajeBusActivo]:
        if not ruta_ids:
            return []
        cursor = self._viajes.find({"ruta_id": {"$in": ruta_ids}, "estado": "en_curso"})
        docs = await cursor.to_list(length=500)
        return [v for doc in docs if (v := self._doc_a_viaje(doc)) is not None]

    async def listar_todos_viajes_activos(self) -> list[ViajeBusActivo]:
        cursor = self._viajes.find({"estado": "en_curso"})
        docs = await cursor.to_list(length=1000)
        return [v for doc in docs if (v := self._doc_a_viaje(doc)) is not None]

    async def obtener_nombre_empresa(self, empresa_id: str) -> str:
        doc = await self._empresas.find_one({"_id": empresa_id})
        if doc and doc.get("razon_social"):
            return str(doc["razon_social"])
        return "Empresa de Transporte"
