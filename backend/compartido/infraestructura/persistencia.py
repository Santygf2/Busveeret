"""Operaciones relacionales compartidas por los adaptadores de los cuatro servicios."""

from contextlib import asynccontextmanager
from contextvars import ContextVar
from copy import deepcopy
import json
from math import asin, cos, radians, sin, sqrt
from urllib.parse import parse_qs, urlsplit
from uuid import UUID

from fastapi.encoders import jsonable_encoder


class ConflictoUnicidad(Exception):
    """Una fila entra en conflicto con una clave única."""


UNICAS = {
    "usuarios": [("correo",)],
    "empresas": [("nit",), ("codigo_empresa",), ("correo",)],
    "suscripciones_wompi": [("referencia_pago",)],
    "conductores_bus": [("empresa_id", "cedula")],
    "vehiculos_particulares": [("placa",)],
}
JSON = {
    "oauth_proveedores",
    "payload_webhook",
    "intentos_auditoria",
    "documentos",
    "desvio_activo",
    "politica_mascotas",
}
ESPACIALES = {
    "rutas_bus": ("geometria", "geometria_desvio"),
    "viajes_bus_activos": ("ubicacion_actual",),
    "rutas_particulares": ("geometria", "ubicacion_actual"),
    "reportes_incidentes": ("ubicacion",),
}
IDENTIFICADORES = {
    "id",
    "usuario_id",
    "empresa_id",
    "ruta_id",
    "conductor_id",
    "viaje_bus_id",
    "vehiculo_id",
    "pasajero_id",
    "mascota_id",
    "ruta_habitual_id",
    "revisado_por",
}
TABLAS = {
    *ESPACIALES,
    *UNICAS,
    "solicitudes_aprobacion",
    "mascotas",
    "reservas_particulares",
}


def identificador(nombre):
    return '"' + nombre.replace('"', '""') + '"'


def uuid_o_nulo(valor):
    try:
        return UUID(str(valor)) if valor is not None else None
    except ValueError:
        return None


def distancia_punto(latitud, longitud, coordenadas):
    lon, lat = coordenadas[:2]
    a = sin(radians(lat - latitud) / 2) ** 2
    a += (
        cos(radians(latitud))
        * cos(radians(lat))
        * sin(radians(lon - longitud) / 2) ** 2
    )
    return 12742000 * asin(sqrt(min(1.0, a)))


class BaseDatosMemoria:
    """Almacén local para Swagger y pruebas sin servicios externos."""

    def __init__(self):
        self.filas = {tabla: {} for tabla in TABLAS}

    def __getitem__(self, tabla):
        return TablaMemoria(tabla, self.filas[tabla])

    async def conectar(self):
        pass

    async def cerrar(self):
        pass


class TablaMemoria:
    def __init__(self, tabla, filas):
        self.tabla = tabla
        self.filas = filas

    @staticmethod
    def _coincide(fila, filtros):
        for campo, criterio in filtros.items():
            principal, _, clave = campo.partition(".")
            valor = fila.get(principal)
            if clave:
                valor = (valor or {}).get(clave)
            if isinstance(criterio, tuple):
                operador, argumento = criterio
                if operador == "en" and valor not in argumento:
                    return False
                if operador == "minimo" and (valor is None or valor < argumento):
                    return False
                if (
                    operador == "contiene"
                    and argumento.casefold() not in (valor or "").casefold()
                ):
                    return False
            elif valor != criterio:
                return False
        return True

    def _validar(self, fila, omitir=None):
        for campos in [("id",), *UNICAS.get(self.tabla, [])]:
            valores = tuple(fila.get(c) for c in campos)
            if None not in valores and any(
                k != omitir and tuple(otra.get(c) for c in campos) == valores
                for k, otra in self.filas.items()
            ):
                raise ConflictoUnicidad

    async def insertar(self, fila):
        self._validar(fila)
        self.filas[fila["id"]] = deepcopy(fila)

    async def insertar_varias(self, filas):
        for fila in filas:
            await self.insertar(fila)

    async def listar(self, filtros, *, limite, orden=None):
        filas = [f for f in self.filas.values() if self._coincide(f, filtros)]
        if orden:
            filas.sort(
                key=lambda f: (f.get(orden) is not None, f.get(orden)), reverse=True
            )
        return deepcopy(filas[:limite])

    async def obtener(self, filtros):
        return next(iter(await self.listar(filtros, limite=1)), None)

    async def actualizar_una(self, filtros, cambios, *, ajuste_cupos=0):
        for clave, fila in self.filas.items():
            if self._coincide(fila, filtros):
                nueva = {**fila, **deepcopy(cambios)}
                if ajuste_cupos:
                    nueva["cupos_disponibles"] = min(
                        fila["capacidad_total"],
                        fila["cupos_disponibles"] + ajuste_cupos,
                    )
                self._validar(nueva, omitir=clave)
                self.filas[clave] = nueva
                return deepcopy(nueva)
        return None

    async def actualizar(self, filtros, cambios):
        await self.actualizar_una(filtros, cambios)

    async def actualizar_varias(self, filtros, cambios):
        filas = await self.listar(filtros, limite=len(self.filas))
        for fila in filas:
            await self.actualizar_una({"id": fila["id"]}, cambios)
        return len(filas)

    async def eliminar(self, filtros):
        fila = await self.obtener(filtros)
        if fila:
            del self.filas[fila["id"]]
        return int(fila is not None)

    async def cercanas(self, filtros, latitud, longitud, radio, *, limite):
        candidatas = await self.listar(filtros, limite=len(self.filas))
        cercanas = []
        for fila in candidatas:
            desvio = fila.get("desvio_activo") or {}
            vigente = desvio if desvio.get("activo", True) and desvio else fila
            puntos = (vigente.get("geometria") or {}).get("coordinates", [])
            paradas = vigente.get("paradas_alternas", vigente.get("paradas", []))
            distancias = [distancia_punto(latitud, longitud, p) for p in puntos]
            paradas_con_distancia = [
                (
                    distancia_punto(latitud, longitud, [p["longitud"], p["latitud"]]),
                    p["nombre"],
                )
                for p in paradas
            ]
            distancia_parada, nombre = min(
                paradas_con_distancia, default=(float("inf"), None)
            )
            distancia = min([distancia_parada, *distancias])
            if distancia <= radio:
                cercanas.append(
                    {**fila, "distancia_metros": distancia, "parada_cercana": nombre}
                )
        return sorted(cercanas, key=lambda f: f["distancia_metros"])[:limite]


class BaseDatosPostgres:
    """Pool asyncpg con transacciones reutilizables por una operación de negocio."""

    def __init__(self, url):
        self.url = url
        self.pool = None
        self._conexion = ContextVar("conexion_postgres", default=None)
        self._ruta_busqueda = None

    def __getitem__(self, tabla):
        if tabla not in TABLAS:
            raise ValueError("Tabla desconocida")
        return TablaPostgres(self, tabla)

    async def conectar(self):
        import asyncpg

        if self.pool is not None:
            return
        if not self.url:
            raise RuntimeError("Configura DATABASE_URL o activa MODO_MEMORIA.")
        url = urlsplit(self.url)
        opciones = parse_qs(url.query)
        es_supabase = (url.hostname or "").endswith((".supabase.co", ".supabase.com"))
        es_pooler = url.port == 6543
        parametros = {}
        if es_supabase and "sslmode" not in opciones:
            parametros["ssl"] = "require"
        if es_pooler:
            parametros["statement_cache_size"] = 0

            async def reiniciar(_conexion):
                # Cada operación usa una transacción y configuración de sesión local.
                pass

            parametros["reset"] = reiniciar
        self.pool = await asyncpg.create_pool(
            self.url, min_size=1, max_size=5, **parametros
        )
        try:
            async with self.pool.acquire() as conexion:
                esquema = await conexion.fetchval(
                    "SELECT n.nspname FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace "
                    "WHERE e.extname='postgis'"
                )
                tabla = await conexion.fetchval(
                    "SELECT to_regclass('busveeret.usuarios')"
                )
                if not esquema or tabla is None:
                    raise RuntimeError(
                        "Aplica backend/migraciones/001_esquema_inicial_postgis.sql."
                    )
                self._ruta_busqueda = f"pg_catalog, busveeret, {identificador(esquema)}"
        except BaseException:
            await self.cerrar()
            raise

    async def cerrar(self):
        if self.pool is not None:
            await self.pool.close()
            self.pool = None

    @asynccontextmanager
    async def transaccion(self):
        activa = self._conexion.get()
        if activa is not None:
            yield activa
            return
        if self.pool is None:
            raise RuntimeError("El pool PostgreSQL no está iniciado.")
        async with self.pool.acquire() as conexion, conexion.transaction():
            await conexion.execute(
                "SELECT set_config('search_path', $1, true)", self._ruta_busqueda
            )
            token = self._conexion.set(conexion)
            try:
                yield conexion
            finally:
                self._conexion.reset(token)


class TablaPostgres:
    def __init__(self, base, tabla):
        self.base = base
        self.tabla = tabla

    @staticmethod
    def _parametro(argumentos, valor):
        argumentos.append(valor)
        return f"${len(argumentos)}"

    def _valor(self, campo, valor, argumentos):
        if campo in IDENTIFICADORES:
            return self._parametro(argumentos, uuid_o_nulo(valor))
        if campo == "conductores_asignados":
            return self._parametro(argumentos, [UUID(str(id_)) for id_ in valor])
        if campo in JSON:
            return self._parametro(
                argumentos,
                json.dumps(jsonable_encoder(valor)) if valor is not None else None,
            )
        if campo in ESPACIALES.get(self.tabla, ()):
            parametro = self._parametro(
                argumentos, json.dumps(valor) if valor is not None else None
            )
            return f"ST_SetSRID(ST_GeomFromGeoJSON({parametro}::text),4326)::geography"
        return self._parametro(argumentos, valor)

    def _condiciones(self, filtros, argumentos):
        condiciones = []
        for campo, criterio in filtros.items():
            principal, _, clave = campo.partition(".")
            expresion = f"t.{identificador(principal)}"
            if clave:
                expresion += f" ->> {self._parametro(argumentos, clave)}::text"
            if isinstance(criterio, tuple):
                operador, valor = criterio
                if operador == "en":
                    valores = (
                        [uuid_o_nulo(v) for v in valor]
                        if campo in IDENTIFICADORES
                        else list(valor)
                    )
                    condiciones.append(
                        f"{expresion} = ANY({self._parametro(argumentos, valores)})"
                    )
                elif operador == "minimo":
                    condiciones.append(
                        f"{expresion} >= {self._valor(campo, valor, argumentos)}"
                    )
                elif operador == "contiene":
                    condiciones.append(
                        f"strpos(lower({expresion}), lower({self._parametro(argumentos, valor)})) > 0"
                    )
                else:
                    raise ValueError("Operador de filtro desconocido")
            elif criterio is None:
                condiciones.append(f"{expresion} IS NULL")
            else:
                condiciones.append(
                    f"{expresion} = {self._valor(campo, criterio, argumentos)}"
                )
        return condiciones

    def _proyeccion(self):
        campos = ["t.*"]
        for campo in ESPACIALES.get(self.tabla, ()):
            campos.append(f"ST_AsGeoJSON(t.{campo}::geometry, 17) AS geo_{campo}")
        if self.tabla == "conductores_bus":
            campos.append("""(SELECT jsonb_agg(jsonb_build_object(
                'hora_inicio', h.hora_inicio, 'hora_fin', h.hora_fin, 'dia_semana', h.dia_semana
                ) ORDER BY h.orden) FROM turnos h WHERE h.conductor_id=t.id) AS horarios_turno""")
        if self.tabla == "rutas_bus":
            for alternas in (False, True):
                alias = "paradas_alternas" if alternas else "paradas"
                campos.append(f"""(SELECT jsonb_agg(jsonb_build_object(
                    'id', p.id, 'nombre', p.nombre, 'orden', p.orden, 'referencia', p.referencia,
                    'ubicacion', ST_AsGeoJSON(p.ubicacion::geometry, 17)::jsonb,
                    'latitud', ST_Y(p.ubicacion::geometry), 'longitud', ST_X(p.ubicacion::geometry)
                    ) ORDER BY p.posicion) FROM paradas_bus p
                    WHERE p.ruta_id=t.id AND p.alterna={str(alternas).lower()}) AS {alias}""")
        return ", ".join(campos)

    def _fila(self, registro):
        fila = dict(registro)
        for campo in IDENTIFICADORES & fila.keys():
            if fila[campo] is not None:
                fila[campo] = str(fila[campo])
        if "conductores_asignados" in fila:
            fila["conductores_asignados"] = [
                str(id_) for id_ in fila["conductores_asignados"]
            ]
        for campo in JSON & fila.keys():
            fila[campo] = json.loads(fila[campo]) if fila[campo] is not None else None
        for campo in ESPACIALES.get(self.tabla, ()):
            geojson = fila.pop(f"geo_{campo}")
            fila[campo] = json.loads(geojson) if geojson is not None else None
        if self.tabla == "conductores_bus":
            fila["horarios_turno"] = json.loads(fila["horarios_turno"] or "[]")
        if self.tabla == "rutas_bus":
            fila["paradas"] = json.loads(fila["paradas"] or "[]")
            alternas = json.loads(fila.pop("paradas_alternas") or "[]")
            geometria = fila.pop("geometria_desvio")
            if fila["desvio_activo"] is not None:
                fila["desvio_activo"].update(
                    geometria=geometria, paradas_alternas=alternas
                )
        return fila

    def _separar_relaciones(self, fila):
        datos = dict(fila)
        relaciones = {}
        if self.tabla == "conductores_bus" and "horarios_turno" in datos:
            relaciones["turnos"] = datos.pop("horarios_turno")
        if self.tabla == "rutas_bus" and "paradas" in datos:
            relaciones["paradas"] = datos.pop("paradas")
            desvio = datos.get("desvio_activo")
            relaciones["paradas_alternas"] = []
            datos["geometria_desvio"] = None
            if desvio is not None:
                datos["desvio_activo"] = dict(desvio)
                datos["geometria_desvio"] = datos["desvio_activo"].pop("geometria")
                relaciones["paradas_alternas"] = datos["desvio_activo"].pop(
                    "paradas_alternas"
                )
        return datos, relaciones

    async def _guardar_relaciones(self, conexion, id_, relaciones):
        if "turnos" in relaciones:
            await conexion.execute("DELETE FROM turnos WHERE conductor_id=$1", id_)
            await conexion.executemany(
                "INSERT INTO turnos (conductor_id, orden, hora_inicio, hora_fin, dia_semana) "
                "VALUES ($1,$2,$3,$4,$5)",
                [
                    (id_, i, h["hora_inicio"], h["hora_fin"], h["dia_semana"])
                    for i, h in enumerate(relaciones["turnos"])
                ],
            )
        if "paradas" in relaciones:
            await conexion.execute("DELETE FROM paradas_bus WHERE ruta_id=$1", id_)
            await conexion.executemany(
                "INSERT INTO paradas_bus (id,ruta_id,alterna,posicion,nombre,orden,referencia,ubicacion) "
                "VALUES ($1,$2,$3,$4,$5,$6,$7,ST_SetSRID(ST_GeomFromGeoJSON($8::text),4326)::geography)",
                [
                    (
                        UUID(p["id"]),
                        id_,
                        alterna,
                        i,
                        p["nombre"],
                        p["orden"],
                        p["referencia"],
                        json.dumps(p["ubicacion"]),
                    )
                    for alterna, clave in (
                        (False, "paradas"),
                        (True, "paradas_alternas"),
                    )
                    for i, p in enumerate(relaciones[clave])
                ],
            )

    async def insertar(self, fila):
        from asyncpg import UniqueViolationError

        datos, relaciones = self._separar_relaciones(fila)
        argumentos = []
        columnas = ", ".join(map(identificador, datos))
        valores = ", ".join(self._valor(c, v, argumentos) for c, v in datos.items())
        try:
            async with self.base.transaccion() as conexion:
                id_ = await conexion.fetchval(
                    f"INSERT INTO {self.tabla} ({columnas}) VALUES ({valores}) RETURNING id",
                    *argumentos,
                )
                await self._guardar_relaciones(conexion, id_, relaciones)
        except UniqueViolationError as error:
            raise ConflictoUnicidad from error

    async def listar(self, filtros, *, limite, orden=None):
        argumentos = []
        condiciones = self._condiciones(filtros, argumentos)
        donde = " AND ".join(condiciones) or "TRUE"
        ordenar = (
            f"ORDER BY t.{identificador(orden)} DESC, t.id"
            if orden
            else "ORDER BY t.id"
        )
        consulta = (
            f"SELECT {self._proyeccion()} FROM {self.tabla} t WHERE {donde} {ordenar}"
        )
        consulta += f" LIMIT {self._parametro(argumentos, limite)}"
        async with self.base.transaccion() as conexion:
            filas = await conexion.fetch(consulta, *argumentos)
        return [self._fila(f) for f in filas]

    async def obtener(self, filtros):
        return next(iter(await self.listar(filtros, limite=1)), None)

    async def _actualizar(self, filtros, cambios, ajuste_cupos=0):
        datos, relaciones = self._separar_relaciones(cambios)
        datos.pop("id", None)
        argumentos = []
        asignaciones = [
            f"{identificador(c)} = {self._valor(c, v, argumentos)}"
            for c, v in datos.items()
        ]
        if ajuste_cupos:
            suma = f"cupos_disponibles + {self._parametro(argumentos, ajuste_cupos)}"
            asignaciones.append(f"cupos_disponibles = LEAST(capacidad_total, {suma})")
        donde = " AND ".join(self._condiciones(filtros, argumentos))
        async with self.base.transaccion() as conexion:
            ids = await conexion.fetch(
                f"UPDATE {self.tabla} t SET {', '.join(asignaciones)} WHERE {donde} RETURNING id",
                *argumentos,
            )
            for registro in ids:
                await self._guardar_relaciones(conexion, registro["id"], relaciones)
        return ids

    async def actualizar_una(self, filtros, cambios, *, ajuste_cupos=0):
        async with self.base.transaccion():
            ids = await self._actualizar(filtros, cambios, ajuste_cupos)
            return await self.obtener({"id": ids[0]["id"]}) if ids else None

    async def actualizar(self, filtros, cambios):
        from asyncpg import UniqueViolationError

        try:
            await self._actualizar(filtros, cambios)
        except UniqueViolationError as error:
            raise ConflictoUnicidad from error

    async def actualizar_varias(self, filtros, cambios):
        return len(await self._actualizar(filtros, cambios))

    async def eliminar(self, filtros):
        argumentos = []
        donde = " AND ".join(self._condiciones(filtros, argumentos))
        async with self.base.transaccion() as conexion:
            filas = await conexion.fetch(
                f"DELETE FROM {self.tabla} t WHERE {donde} RETURNING id", *argumentos
            )
        return len(filas)

    async def cercanas(self, filtros, latitud, longitud, radio, *, limite):
        argumentos = [longitud, latitud, radio]
        punto = "ST_SetSRID(ST_MakePoint($1,$2),4326)::geography"
        condiciones = self._condiciones(filtros, argumentos)
        lateral = ""
        proyeccion = ""
        distancia = f"ST_Distance(t.geometria, {punto})"
        cerca = f"ST_DWithin(t.geometria, {punto}, $3)"
        if self.tabla == "rutas_bus":
            activo = "COALESCE((t.desvio_activo->>'activo')::boolean, false)"
            cerca = (
                f"(({activo} AND ST_DWithin(t.geometria_desvio, {punto}, $3)) OR "
                f"(NOT {activo} AND {cerca}) OR parada.distancia IS NOT NULL)"
            )
            distancia = f"LEAST(ST_Distance(CASE WHEN {activo} THEN t.geometria_desvio ELSE t.geometria END, {punto}), parada.distancia)"
            lateral = f"""LEFT JOIN LATERAL (
                SELECT p.nombre, ST_Distance(p.ubicacion, {punto}) AS distancia
                FROM paradas_bus p WHERE p.ruta_id=t.id AND p.alterna={activo}
                    AND ST_DWithin(p.ubicacion, {punto}, $3)
                ORDER BY distancia, p.posicion LIMIT 1
            ) parada ON TRUE"""
            proyeccion = ", parada.nombre AS parada_cercana"
        condiciones.append(cerca)
        consulta = f"""SELECT {self._proyeccion()}, {distancia} AS distancia_metros {proyeccion}
            FROM {self.tabla} t {lateral} WHERE {" AND ".join(condiciones)}
            ORDER BY distancia_metros, t.id LIMIT {self._parametro(argumentos, limite)}"""
        async with self.base.transaccion() as conexion:
            filas = await conexion.fetch(consulta, *argumentos)
        return [self._fila(f) for f in filas]
