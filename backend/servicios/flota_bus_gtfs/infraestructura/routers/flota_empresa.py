"""Routers REST y WebSocket de Dashboard Empresa (`/flota/conductores`, `/flota/rutas`, `/flota/tablero`)."""

import asyncio
from typing import Any

from fastapi import APIRouter, Depends, Query, WebSocket, WebSocketDisconnect, status

from compartido.dominio.excepciones import ErrorAutorizacion
from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT
from servicios.flota_bus_gtfs.aplicacion.casos_uso_flota import (
    GestionarConductoresFlota,
    GestionarRutasFlota,
    ObtenerTableroFlotaEmpresa,
)
from servicios.flota_bus_gtfs.aplicacion.casos_uso_pasajero import ObtenerFeedsGTFS
from servicios.flota_bus_gtfs.dominio.entidades import (
    ConductorBus,
    ParadaBus,
    RutaBus,
    TurnoHorario,
    ViajeBusActivo,
)
from servicios.flota_bus_gtfs.infraestructura.adaptador_redis_pubsub import (
    AdaptadorRedisTiempoReal,
)
from servicios.flota_bus_gtfs.infraestructura.dependencias import (
    ContenedorFlota,
    obtener_contenedor,
    requerir_roles,
)
from servicios.flota_bus_gtfs.infraestructura.esquemas_http import (
    ActualizarConductorBusPeticion,
    ActualizarRutaBusPeticion,
    ConductorBusRespuesta,
    ConfigurarDesvioPeticion,
    CrearConductorBusPeticion,
    CrearRutaBusPeticion,
    DesvioRutaRespuesta,
    ParadaBusDTO,
    RutaBusRespuesta,
    TableroFlotaRespuesta,
    TurnoHorarioDTO,
    ViajeBusActivoRespuesta,
)

router = APIRouter(prefix="/flota", tags=["Administración de Flota (Empresa)"])


def mapear_conductor(c: ConductorBus) -> ConductorBusRespuesta:
    return ConductorBusRespuesta(
        id=c.id,
        empresa_id=c.empresa_id,
        cedula=c.cedula,
        nombre=c.nombre,
        horarios_turno=[
            TurnoHorarioDTO(
                hora_inicio=t.hora_inicio,
                hora_fin=t.hora_fin,
                dia_semana=t.dia_semana,
            )
            for t in c.horarios_turno
        ],
        ruta_habitual_id=c.ruta_habitual_id,
        activo=c.activo,
        creado_en=c.creado_en,
    )


def mapear_parada(p: ParadaBus) -> ParadaBusDTO:
    return ParadaBusDTO(
        id=p.id,
        nombre=p.nombre,
        latitud=p.latitud,
        longitud=p.longitud,
        orden=p.orden,
        referencia=p.referencia,
    )


def mapear_ruta(r: RutaBus) -> RutaBusRespuesta:
    desvio = None
    if r.desvio_activo is not None:
        desvio = DesvioRutaRespuesta(
            motivo=r.desvio_activo.motivo,
            geometria=r.desvio_activo.geometria,
            paradas_alternas=[mapear_parada(p) for p in r.desvio_activo.paradas_alternas],
            activo=r.desvio_activo.activo,
            actualizado_en=r.desvio_activo.actualizado_en,
        )
    return RutaBusRespuesta(
        id=r.id,
        empresa_id=r.empresa_id,
        nombre=r.nombre,
        origen=r.origen,
        destino=r.destino,
        tarifa_cop=r.tarifa_cop,
        geometria=r.geometria,
        geometria_vigente=r.geometria_vigente(),
        duracion_estimada_min=r.duracion_estimada_min,
        usa_paradas=r.usa_paradas,
        paradas=[mapear_parada(p) for p in r.paradas],
        desvio_activo=desvio,
        conductores_asignados=r.conductores_asignados,
        activa=r.activa,
    )


def mapear_viaje(v: ViajeBusActivo) -> ViajeBusActivoRespuesta:
    return ViajeBusActivoRespuesta(
        id=v.id,
        ruta_id=v.ruta_id,
        empresa_id=v.empresa_id,
        conductor_id=v.conductor_id,
        latitud=v.latitud,
        longitud=v.longitud,
        velocidad_kmh=v.velocidad_kmh,
        rumbo_grados=v.rumbo_grados,
        estado=v.estado,
        iniciado_en=v.iniciado_en,
        fin_turno_en=v.fin_turno_en,
        finalizado_en=v.finalizado_en,
        ultima_actualizacion=v.ultima_actualizacion,
    )


def _exigir_empresa_id(datos_token: DatosTokenJWT) -> str:
    if not datos_token.empresa_id:
        raise ErrorAutorizacion("La cuenta administrativa no tiene empresa asociada.")
    return datos_token.empresa_id


# === CRUD Conductores y Turnos ===


@router.post(
    "/conductores",
    response_model=ConductorBusRespuesta,
    status_code=status.HTTP_201_CREATED,
    summary="Registrar conductor de bus y sus turnos horarios",
)
async def crear_conductor(
    peticion: CrearConductorBusPeticion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> ConductorBusRespuesta:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = GestionarConductoresFlota(contenedor.repo_flota)
    turnos = [
        TurnoHorario(
            hora_inicio=t.hora_inicio,
            hora_fin=t.hora_fin,
            dia_semana=t.dia_semana,
        )
        for t in peticion.horarios_turno
    ]
    conductor = await caso_uso.crear(
        empresa_id=empresa_id,
        cedula=peticion.cedula,
        nombre=peticion.nombre,
        horarios_turno=turnos,
        ruta_habitual_id=peticion.ruta_habitual_id,
    )
    return mapear_conductor(conductor)


@router.get(
    "/conductores",
    response_model=list[ConductorBusRespuesta],
    summary="Listar conductores registrados en la empresa",
)
async def listar_conductores(
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> list[ConductorBusRespuesta]:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = GestionarConductoresFlota(contenedor.repo_flota)
    return [mapear_conductor(c) for c in await caso_uso.listar(empresa_id)]


@router.put(
    "/conductores/{conductor_id}",
    response_model=ConductorBusRespuesta,
    summary="Editar datos, turnos o estado de un conductor",
)
async def actualizar_conductor(
    conductor_id: str,
    peticion: ActualizarConductorBusPeticion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> ConductorBusRespuesta:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = GestionarConductoresFlota(contenedor.repo_flota)
    turnos = (
        [
            TurnoHorario(
                hora_inicio=t.hora_inicio,
                hora_fin=t.hora_fin,
                dia_semana=t.dia_semana,
            )
            for t in peticion.horarios_turno
        ]
        if peticion.horarios_turno is not None
        else None
    )
    conductor = await caso_uso.actualizar(
        empresa_id=empresa_id,
        conductor_id=conductor_id,
        nombre=peticion.nombre,
        horarios_turno=turnos,
        ruta_habitual_id=peticion.ruta_habitual_id,
        activo=peticion.activo,
        # `null` explícito quita la ruta; si el campo no viene, se conserva.
        quitar_ruta_habitual=(
            "ruta_habitual_id" in peticion.model_fields_set
            and peticion.ruta_habitual_id is None
        ),
    )
    return mapear_conductor(conductor)


@router.delete(
    "/conductores/{conductor_id}",
    response_model=ConductorBusRespuesta,
    summary="Desactivar un conductor de bus",
)
async def desactivar_conductor(
    conductor_id: str,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> ConductorBusRespuesta:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = GestionarConductoresFlota(contenedor.repo_flota)
    return mapear_conductor(await caso_uso.desactivar(empresa_id, conductor_id))


# === CRUD Rutas, Paradas Opcionales y Desvíos ===


@router.post(
    "/rutas",
    response_model=RutaBusRespuesta,
    status_code=status.HTTP_201_CREATED,
    summary="Crear ruta habitual de bus (con paradas opcionales)",
)
async def crear_ruta(
    peticion: CrearRutaBusPeticion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> RutaBusRespuesta:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = GestionarRutasFlota(contenedor.repo_flota, contenedor.publicador_tiempo_real)
    paradas = [
        ParadaBus(
            nombre=p.nombre,
            latitud=p.latitud,
            longitud=p.longitud,
            orden=p.orden,
            referencia=p.referencia,
        )
        for p in peticion.paradas
    ]
    ruta = await caso_uso.crear(
        empresa_id=empresa_id,
        nombre=peticion.nombre,
        origen=peticion.origen,
        destino=peticion.destino,
        tarifa_cop=peticion.tarifa_cop,
        geometria=peticion.geometria,
        duracion_estimada_min=peticion.duracion_estimada_min,
        usa_paradas=peticion.usa_paradas,
        paradas=paradas,
        conductores_asignados=peticion.conductores_asignados,
    )
    return mapear_ruta(ruta)


@router.get(
    "/rutas",
    response_model=list[RutaBusRespuesta],
    summary="Listar rutas configuradas por la empresa",
)
async def listar_rutas(
    datos_token: DatosTokenJWT = Depends(
        requerir_roles(RolUsuario.ADMIN_EMPRESA, RolUsuario.CONDUCTOR_BUS)
    ),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> list[RutaBusRespuesta]:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = GestionarRutasFlota(contenedor.repo_flota, contenedor.publicador_tiempo_real)
    return [mapear_ruta(r) for r in await caso_uso.listar(empresa_id)]


@router.put(
    "/rutas/{ruta_id}",
    response_model=RutaBusRespuesta,
    summary="Editar ruta habitual o configuración de paradas",
)
async def actualizar_ruta(
    ruta_id: str,
    peticion: ActualizarRutaBusPeticion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> RutaBusRespuesta:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = GestionarRutasFlota(contenedor.repo_flota, contenedor.publicador_tiempo_real)
    paradas = (
        [
            ParadaBus(
                nombre=p.nombre,
                latitud=p.latitud,
                longitud=p.longitud,
                orden=p.orden,
                referencia=p.referencia,
            )
            for p in peticion.paradas
        ]
        if peticion.paradas is not None
        else None
    )
    ruta = await caso_uso.actualizar(
        empresa_id=empresa_id,
        ruta_id=ruta_id,
        nombre=peticion.nombre,
        origen=peticion.origen,
        destino=peticion.destino,
        tarifa_cop=peticion.tarifa_cop,
        geometria=peticion.geometria,
        duracion_estimada_min=peticion.duracion_estimada_min,
        usa_paradas=peticion.usa_paradas,
        paradas=paradas,
        conductores_asignados=peticion.conductores_asignados,
        activa=peticion.activa,
    )
    return mapear_ruta(ruta)


@router.put(
    "/rutas/{ruta_id}/desvio",
    response_model=RutaBusRespuesta,
    summary="Activar o desactivar desvío temporal en una ruta",
    description="Publica inmediatamente el nuevo trazado a conductores y pasajeros vía Redis Pub/Sub.",
)
async def configurar_desvio_ruta(
    ruta_id: str,
    peticion: ConfigurarDesvioPeticion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> RutaBusRespuesta:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = GestionarRutasFlota(contenedor.repo_flota, contenedor.publicador_tiempo_real)
    paradas_alt = [
        ParadaBus(
            nombre=p.nombre,
            latitud=p.latitud,
            longitud=p.longitud,
            orden=p.orden,
            referencia=p.referencia,
        )
        for p in peticion.paradas_alternas
    ]
    ruta = await caso_uso.configurar_desvio(
        empresa_id=empresa_id,
        ruta_id=ruta_id,
        activo=peticion.activo,
        motivo=peticion.motivo,
        geometria=peticion.geometria,
        paradas_alternas=paradas_alt,
    )
    return mapear_ruta(ruta)


@router.get(
    "/rutas/gtfs-estatico",
    summary="Exportar proyección GTFS estático de las rutas de la empresa",
)
async def exportar_gtfs_estatico(
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> dict[str, Any]:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = ObtenerFeedsGTFS(contenedor.repo_flota, contenedor.exportador_gtfs)
    return await caso_uso.obtener_gtfs_estatico_empresa(empresa_id)


# === Tablero de Monitoreo en Tiempo Real ===


@router.get(
    "/tablero",
    response_model=TableroFlotaRespuesta,
    summary="Consultar tablero en vivo: conductores activos vs. totales y buses en curso",
)
async def obtener_tablero_flota(
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> TableroFlotaRespuesta:
    empresa_id = _exigir_empresa_id(datos_token)
    caso_uso = ObtenerTableroFlotaEmpresa(contenedor.repo_flota)
    resumen = await caso_uso.ejecutar(empresa_id)
    return TableroFlotaRespuesta(
        empresa_id=resumen.empresa_id,
        total_conductores=resumen.total_conductores,
        conductores_habilitados=resumen.conductores_habilitados,
        conductores_en_ruta=resumen.conductores_en_ruta,
        viajes_activos=[mapear_viaje(v) for v in resumen.viajes_activos],
    )


@router.websocket("/tablero/ws")
async def websocket_tablero_empresa(
    websocket: WebSocket,
    token: str = Query(..., description="JWT de acceso del rol `admin_empresa`."),
) -> None:
    """Stream WebSocket en vivo de toda la flota de una empresa suscrito a `empresa:{empresa_id}`."""
    contenedor: ContenedorFlota = websocket.app.state.contenedor
    try:
        datos = contenedor.gestor_jwt.decodificar_token(token, tipo_esperado="acceso")
        if datos.rol_activo != RolUsuario.ADMIN_EMPRESA.value or not datos.empresa_id:
            await websocket.close(code=4403)
            return
    except Exception:
        await websocket.close(code=4401)
        return

    await websocket.accept()
    canal = AdaptadorRedisTiempoReal.canal_empresa(datos.empresa_id)
    try:
        async for evento in contenedor.publicador_tiempo_real.suscribir_canales([canal]):
            await websocket.send_json(evento)
    except (WebSocketDisconnect, asyncio.CancelledError):
        return
