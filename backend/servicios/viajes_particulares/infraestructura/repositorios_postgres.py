"""Repositorios PostgreSQL/PostGIS y cupos atómicos del Módulo 03."""

from datetime import datetime, timezone
from typing import Any

from compartido.infraestructura.persistencia import ConflictoUnicidad


from compartido.dominio.excepciones import ErrorConflicto
from servicios.viajes_particulares.dominio.entidades import (
    EspecieMascota,
    EstadoReservaParticular,
    EstadoRutaParticular,
    Mascota,
    PoliticaMascotas,
    ReservaParticular,
    RutaParticular,
    TamanoMascota,
    TipoRutaParticular,
    TipoVehiculoParticular,
    VehiculoParticular,
)
from servicios.viajes_particulares.dominio.puertos import (
    PuertoRepositorioMascotas,
    PuertoRepositorioParticulares,
)


def _doc_a_mascota(doc: dict[str, Any]) -> Mascota:
    return Mascota(
        id=doc["id"],
        usuario_id=doc["usuario_id"],
        nombre=doc["nombre"],
        especie=EspecieMascota(doc["especie"]),
        raza=doc["raza"],
        tamano=TamanoMascota(doc["tamano"]),
        peso_kg=float(doc["peso_kg"]),
        url_carnet_vacunas=doc["url_carnet_vacunas"],
        clave_carnet_vacunas=doc.get("clave_carnet_vacunas"),
        creado_en=doc["creado_en"],
    )


def _doc_a_vehiculo(doc: dict[str, Any]) -> VehiculoParticular:
    return VehiculoParticular(
        id=doc["id"],
        conductor_id=doc["conductor_id"],
        placa=doc["placa"],
        tipo_vehiculo=TipoVehiculoParticular(doc["tipo_vehiculo"]),
        capacidad_total=int(doc["capacidad_total"]),
        foto_url=doc["foto_url"],
        nombre_conductor=doc["nombre_conductor"],
        foto_conductor_url=doc.get("foto_conductor_url"),
        estado_aprobacion=doc.get("estado_aprobacion", "aprobado"),
        creado_en=doc["creado_en"],
    )


def _doc_a_ruta(doc: dict[str, Any]) -> RutaParticular:
    pol = doc.get("politica_mascotas") or {}
    tamano_max_raw = pol.get("tamano_maximo")
    politica = PoliticaMascotas(
        acepta_mascotas=bool(pol.get("acepta_mascotas", False)),
        especies_permitidas=[
            EspecieMascota(e) for e in pol.get("especies_permitidas", [])
        ],
        tamano_maximo=TamanoMascota(tamano_max_raw) if tamano_max_raw else None,
    )
    return RutaParticular(
        id=doc["id"],
        conductor_id=doc["conductor_id"],
        vehiculo_id=doc["vehiculo_id"],
        tipo=TipoRutaParticular(doc["tipo"]),
        origen_nombre=doc["origen_nombre"],
        destino_nombre=doc["destino_nombre"],
        hora_salida=doc["hora_salida"],
        geometria=doc["geometria"],
        ubicacion_actual=doc.get("ubicacion_actual"),
        precio_individual_cop=int(doc["precio_individual_cop"]),
        capacidad_total=int(doc["capacidad_total"]),
        cupos_disponibles=int(doc["cupos_disponibles"]),
        politica_mascotas=politica,
        estado=EstadoRutaParticular(doc["estado"]),
        placa_vehiculo=doc["placa_vehiculo"],
        tipo_vehiculo=doc["tipo_vehiculo"],
        foto_vehiculo_url=doc["foto_vehiculo_url"],
        nombre_conductor=doc["nombre_conductor"],
        foto_conductor_url=doc.get("foto_conductor_url"),
        creado_en=doc["creado_en"],
        actualizado_en=doc["actualizado_en"],
    )


def _doc_a_reserva(doc: dict[str, Any]) -> ReservaParticular:
    return ReservaParticular(
        id=doc["id"],
        ruta_id=doc["ruta_id"],
        conductor_id=doc["conductor_id"],
        pasajero_id=doc["pasajero_id"],
        cantidad_personas=int(doc["cantidad_personas"]),
        lleva_mascota=bool(doc["lleva_mascota"]),
        mascota_id=doc.get("mascota_id"),
        estado=EstadoReservaParticular(doc["estado"]),
        nota_pasajero=doc.get("nota_pasajero"),
        creado_en=doc["creado_en"],
        actualizado_en=doc["actualizado_en"],
    )


class RepositorioMascotasPostgres(PuertoRepositorioMascotas):
    """Adaptador PostgreSQL para las mascotas de los pasajeros."""

    def __init__(self, base_datos: Any) -> None:
        self._col = base_datos["mascotas"]

    async def crear_mascota(self, mascota: Mascota) -> Mascota:
        doc = {
            "id": mascota.id,
            "usuario_id": mascota.usuario_id,
            "nombre": mascota.nombre,
            "especie": mascota.especie.value,
            "raza": mascota.raza,
            "tamano": mascota.tamano.value,
            "peso_kg": mascota.peso_kg,
            "url_carnet_vacunas": mascota.url_carnet_vacunas,
            "clave_carnet_vacunas": mascota.clave_carnet_vacunas,
            "creado_en": mascota.creado_en,
        }
        await self._col.insertar(doc)
        return mascota

    async def obtener_mascota_por_id(self, mascota_id: str) -> Mascota | None:
        doc = await self._col.obtener({"id": mascota_id})
        return _doc_a_mascota(doc) if doc else None

    async def listar_mascotas_por_usuario(self, usuario_id: str) -> list[Mascota]:
        docs = await self._col.listar({"usuario_id": usuario_id}, limite=100)
        return [_doc_a_mascota(d) for d in docs]

    async def eliminar_mascota(self, mascota_id: str, usuario_id: str) -> bool:
        resultado = await self._col.eliminar(
            {"id": mascota_id, "usuario_id": usuario_id}
        )
        return resultado > 0


class RepositorioParticularesPostgres(PuertoRepositorioParticulares):
    """Adaptador PostgreSQL con operaciones atómicas para cupos."""

    def __init__(self, base_datos: Any) -> None:
        self._db = base_datos
        self._usuarios = base_datos["usuarios"]
        self._vehiculos = base_datos["vehiculos_particulares"]
        self._rutas = base_datos["rutas_particulares"]
        self._reservas = base_datos["reservas_particulares"]

    async def obtener_estado_aprobacion_conductor(
        self, conductor_id: str
    ) -> str | None:
        doc = await self._usuarios.obtener({"id": conductor_id})
        if doc is None:
            return None
        return doc.get("estado_conductor_particular")

    async def guardar_vehiculo(
        self, vehiculo: VehiculoParticular
    ) -> VehiculoParticular:
        doc = {
            "id": vehiculo.id,
            "conductor_id": vehiculo.conductor_id,
            "placa": vehiculo.placa,
            "tipo_vehiculo": vehiculo.tipo_vehiculo.value,
            "capacidad_total": vehiculo.capacidad_total,
            "foto_url": vehiculo.foto_url,
            "nombre_conductor": vehiculo.nombre_conductor,
            "foto_conductor_url": vehiculo.foto_conductor_url,
            "estado_aprobacion": vehiculo.estado_aprobacion,
            "creado_en": vehiculo.creado_en,
        }
        try:
            await self._vehiculos.insertar(doc)
        except ConflictoUnicidad as exc:
            raise ErrorConflicto(
                f"Ya existe un vehículo particular registrado con la placa '{vehiculo.placa}'.",
                codigo="PLACA_DUPLICADA",
            ) from exc
        return vehiculo

    async def obtener_vehiculo_por_id(
        self, vehiculo_id: str
    ) -> VehiculoParticular | None:
        doc = await self._vehiculos.obtener({"id": vehiculo_id})
        return _doc_a_vehiculo(doc) if doc else None

    async def listar_vehiculos_conductor(
        self, conductor_id: str
    ) -> list[VehiculoParticular]:
        docs = await self._vehiculos.listar({"conductor_id": conductor_id}, limite=50)
        return [_doc_a_vehiculo(d) for d in docs]

    async def crear_ruta(self, ruta: RutaParticular) -> RutaParticular:
        doc = {
            "id": ruta.id,
            "conductor_id": ruta.conductor_id,
            "vehiculo_id": ruta.vehiculo_id,
            "tipo": ruta.tipo.value,
            "origen_nombre": ruta.origen_nombre,
            "destino_nombre": ruta.destino_nombre,
            "hora_salida": ruta.hora_salida,
            "geometria": ruta.geometria,
            "ubicacion_actual": ruta.ubicacion_actual,
            "precio_individual_cop": ruta.precio_individual_cop,
            "capacidad_total": ruta.capacidad_total,
            "cupos_disponibles": ruta.cupos_disponibles,
            "politica_mascotas": {
                "acepta_mascotas": ruta.politica_mascotas.acepta_mascotas,
                "especies_permitidas": [
                    e.value for e in ruta.politica_mascotas.especies_permitidas
                ],
                "tamano_maximo": (
                    ruta.politica_mascotas.tamano_maximo.value
                    if ruta.politica_mascotas.tamano_maximo
                    else None
                ),
            },
            "estado": ruta.estado.value,
            "placa_vehiculo": ruta.placa_vehiculo,
            "tipo_vehiculo": ruta.tipo_vehiculo,
            "foto_vehiculo_url": ruta.foto_vehiculo_url,
            "nombre_conductor": ruta.nombre_conductor,
            "foto_conductor_url": ruta.foto_conductor_url,
            "creado_en": ruta.creado_en,
            "actualizado_en": ruta.actualizado_en,
        }
        await self._rutas.insertar(doc)
        return ruta

    async def obtener_ruta_por_id(self, ruta_id: str) -> RutaParticular | None:
        doc = await self._rutas.obtener({"id": ruta_id})
        return _doc_a_ruta(doc) if doc else None

    async def listar_rutas_conductor(
        self, conductor_id: str, solo_activas: bool = False
    ) -> list[RutaParticular]:
        filtro: dict[str, Any] = {"conductor_id": conductor_id}
        if solo_activas:
            filtro["estado"] = (
                "en",
                [
                    EstadoRutaParticular.EN_CURSO.value,
                    EstadoRutaParticular.PROGRAMADA.value,
                ],
            )
        docs = await self._rutas.listar(filtro, limite=100)
        return [_doc_a_ruta(d) for d in docs]

    async def actualizar_ubicacion_ruta(
        self, ruta_id: str, conductor_id: str, latitud: float, longitud: float
    ) -> RutaParticular | None:
        doc = await self._rutas.actualizar_una(
            {"id": ruta_id, "conductor_id": conductor_id},
            {
                "ubicacion_actual": {
                    "type": "Point",
                    "coordinates": [longitud, latitud],
                },
                "actualizado_en": datetime.now(timezone.utc),
            },
        )
        return _doc_a_ruta(doc) if doc else None

    async def actualizar_estado_ruta(
        self, ruta_id: str, nuevo_estado: EstadoRutaParticular
    ) -> RutaParticular | None:
        doc = await self._rutas.actualizar_una(
            {"id": ruta_id},
            {
                "estado": nuevo_estado.value,
                "actualizado_en": datetime.now(timezone.utc),
            },
        )
        return _doc_a_ruta(doc) if doc else None

    async def buscar_rutas_compatibles(
        self,
        destino_lat: float,
        destino_lon: float,
        radio_metros: float,
        cantidad_personas: int,
        tipo: TipoRutaParticular | None = None,
    ) -> list[tuple[RutaParticular, float]]:
        estados_busqueda = (
            [tipo.value]
            if tipo is not None
            else [
                EstadoRutaParticular.EN_CURSO.value,
                EstadoRutaParticular.PROGRAMADA.value,
            ]
        )
        filtro_base: dict[str, Any] = {
            "estado": ("en", estados_busqueda),
            "cupos_disponibles": ("minimo", cantidad_personas),
        }

        docs = await self._rutas.cercanas(
            filtro_base, destino_lat, destino_lon, radio_metros, limite=100
        )
        return [(_doc_a_ruta(doc), doc["distancia_metros"]) for doc in docs]

    async def crear_reserva(self, reserva: ReservaParticular) -> ReservaParticular:
        doc = {
            "id": reserva.id,
            "ruta_id": reserva.ruta_id,
            "conductor_id": reserva.conductor_id,
            "pasajero_id": reserva.pasajero_id,
            "cantidad_personas": reserva.cantidad_personas,
            "lleva_mascota": reserva.lleva_mascota,
            "mascota_id": reserva.mascota_id,
            "estado": reserva.estado.value,
            "nota_pasajero": reserva.nota_pasajero,
            "creado_en": reserva.creado_en,
            "actualizado_en": reserva.actualizado_en,
        }
        await self._reservas.insertar(doc)
        return reserva

    async def obtener_reserva_por_id(self, reserva_id: str) -> ReservaParticular | None:
        doc = await self._reservas.obtener({"id": reserva_id})
        return _doc_a_reserva(doc) if doc else None

    async def listar_reservas_por_ruta(self, ruta_id: str) -> list[ReservaParticular]:
        docs = await self._reservas.listar({"ruta_id": ruta_id}, limite=200)
        return [_doc_a_reserva(d) for d in docs]

    async def listar_reservas_por_pasajero(
        self, pasajero_id: str
    ) -> list[ReservaParticular]:
        docs = await self._reservas.listar({"pasajero_id": pasajero_id}, limite=200)
        return [_doc_a_reserva(d) for d in docs]

    async def descontar_cupos_atomico(
        self, ruta_id: str, cantidad_personas: int
    ) -> RutaParticular | None:
        doc = await self._rutas.actualizar_una(
            {
                "id": ruta_id,
                "cupos_disponibles": ("minimo", cantidad_personas),
                "estado": (
                    "en",
                    [
                        EstadoRutaParticular.EN_CURSO.value,
                        EstadoRutaParticular.PROGRAMADA.value,
                    ],
                ),
            },
            {"actualizado_en": datetime.now(timezone.utc)},
            ajuste_cupos=-cantidad_personas,
        )
        return _doc_a_ruta(doc) if doc else None

    async def liberar_cupos_atomico(
        self, ruta_id: str, cantidad_personas: int
    ) -> RutaParticular | None:
        doc = await self._rutas.actualizar_una(
            {
                "id": ruta_id,
                "estado": (
                    "en",
                    [
                        EstadoRutaParticular.EN_CURSO.value,
                        EstadoRutaParticular.PROGRAMADA.value,
                    ],
                ),
            },
            {"actualizado_en": datetime.now(timezone.utc)},
            ajuste_cupos=cantidad_personas,
        )
        return _doc_a_ruta(doc) if doc else None

    async def transicionar_estado_reserva_atomico(
        self,
        reserva_id: str,
        estados_esperados: list[EstadoReservaParticular],
        nuevo_estado: EstadoReservaParticular,
    ) -> ReservaParticular | None:
        doc = await self._reservas.actualizar_una(
            {
                "id": reserva_id,
                "estado": ("en", [e.value for e in estados_esperados]),
            },
            {
                "estado": nuevo_estado.value,
                "actualizado_en": datetime.now(timezone.utc),
            },
        )
        return _doc_a_reserva(doc) if doc else None

    async def cerrar_reservas_activas_de_ruta(self, ruta_id: str) -> int:
        ahora = datetime.now(timezone.utc)
        res_aceptadas = await self._reservas.actualizar_varias(
            {"ruta_id": ruta_id, "estado": EstadoReservaParticular.ACEPTADA.value},
            {
                "estado": EstadoReservaParticular.COMPLETADA.value,
                "actualizado_en": ahora,
            },
        )
        res_pendientes = await self._reservas.actualizar_varias(
            {"ruta_id": ruta_id, "estado": EstadoReservaParticular.PENDIENTE.value},
            {
                "estado": EstadoReservaParticular.CANCELADA.value,
                "actualizado_en": ahora,
            },
        )
        return int(res_aceptadas + res_pendientes)
