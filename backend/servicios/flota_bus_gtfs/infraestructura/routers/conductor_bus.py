"""Router REST y WebSocket de Operación del Conductor de Bus (`/conductor-bus/viaje`)."""

from typing import Any

from fastapi import APIRouter, Depends, Query, WebSocket, WebSocketDisconnect, status

from compartido.dominio.excepciones import ErrorAutorizacion
from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT
from servicios.flota_bus_gtfs.aplicacion.casos_uso_conductor import (
    FinalizarRutaConductorBus,
    IniciarRutaConductorBus,
    RegistrarTelemetriaBus,
)
from servicios.flota_bus_gtfs.infraestructura.dependencias import (
    ContenedorFlota,
    obtener_contenedor,
    requerir_roles,
)
from servicios.flota_bus_gtfs.infraestructura.esquemas_http import (
    IniciarViajeBusPeticion,
    TelemetriaBusPeticion,
    ViajeBusActivoRespuesta,
)
from servicios.flota_bus_gtfs.infraestructura.routers.flota_empresa import mapear_viaje

router = APIRouter(prefix="/conductor-bus/viaje", tags=["Operación Conductor de Bus"])


@router.post(
    "/iniciar",
    response_model=ViajeBusActivoRespuesta,
    status_code=status.HTTP_201_CREATED,
    summary="Iniciar ruta de bus validando turno (margen 10 min y finalización dentro de horario)",
)
async def iniciar_viaje(
    peticion: IniciarViajeBusPeticion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_BUS)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> ViajeBusActivoRespuesta:
    if not datos_token.empresa_id:
        raise ErrorAutorizacion("El token del conductor no contiene `empresa_id`.")

    caso_uso = IniciarRutaConductorBus(
        repo_flota=contenedor.repo_flota,
        publicador=contenedor.publicador_tiempo_real,
        exportador_gtfs=contenedor.exportador_gtfs,
    )
    viaje = await caso_uso.ejecutar(
        conductor_id=datos_token.usuario_id,
        empresa_id=datos_token.empresa_id,
        ruta_id=peticion.ruta_id,
        latitud_inicial=peticion.latitud_inicial,
        longitud_inicial=peticion.longitud_inicial,
    )
    return mapear_viaje(viaje)


@router.post(
    "/telemetria",
    response_model=ViajeBusActivoRespuesta,
    summary="Enviar posición GPS del bus activo (HTTP fallback) y publicar GTFS-RT",
)
async def enviar_telemetria(
    peticion: TelemetriaBusPeticion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_BUS)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> ViajeBusActivoRespuesta:
    caso_uso = RegistrarTelemetriaBus(
        repo_flota=contenedor.repo_flota,
        publicador=contenedor.publicador_tiempo_real,
        exportador_gtfs=contenedor.exportador_gtfs,
    )
    viaje, _ = await caso_uso.ejecutar(
        conductor_id=datos_token.usuario_id,
        latitud=peticion.latitud,
        longitud=peticion.longitud,
        velocidad_kmh=peticion.velocidad_kmh,
        rumbo_grados=peticion.rumbo_grados,
    )
    return mapear_viaje(viaje)


@router.post(
    "/finalizar",
    response_model=ViajeBusActivoRespuesta,
    summary="Finalizar la ruta activa del conductor y detener difusión GPS",
)
async def finalizar_viaje(
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_BUS)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> ViajeBusActivoRespuesta:
    caso_uso = FinalizarRutaConductorBus(
        repo_flota=contenedor.repo_flota,
        publicador=contenedor.publicador_tiempo_real,
    )
    viaje = await caso_uso.ejecutar(conductor_id=datos_token.usuario_id)
    return mapear_viaje(viaje)


@router.get(
    "/activo",
    response_model=ViajeBusActivoRespuesta | None,
    summary="Consultar el viaje actualmente en curso del conductor",
)
async def obtener_viaje_activo(
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_BUS)),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> ViajeBusActivoRespuesta | None:
    viaje = await contenedor.repo_flota.buscar_viaje_activo_por_conductor(datos_token.usuario_id)
    return mapear_viaje(viaje) if viaje else None


@router.websocket("/ws")
async def websocket_telemetria_conductor(
    websocket: WebSocket,
    token: str = Query(..., description="JWT de acceso del rol `conductor_bus`."),
) -> None:
    """WebSocket bidireccional para que el conductor emita GPS cada 3–5 s con baja latencia."""
    contenedor: ContenedorFlota = websocket.app.state.contenedor
    try:
        datos = contenedor.gestor_jwt.decodificar_token(token, tipo_esperado="acceso")
        if datos.rol_activo != RolUsuario.CONDUCTOR_BUS.value:
            await websocket.close(code=4403)
            return
    except Exception:
        await websocket.close(code=4401)
        return

    await websocket.accept()
    caso_uso = RegistrarTelemetriaBus(
        repo_flota=contenedor.repo_flota,
        publicador=contenedor.publicador_tiempo_real,
        exportador_gtfs=contenedor.exportador_gtfs,
    )
    try:
        while True:
            carga: dict[str, Any] = await websocket.receive_json()
            viaje, evento_gtfs = await caso_uso.ejecutar(
                conductor_id=datos.usuario_id,
                latitud=float(carga["latitud"]),
                longitud=float(carga["longitud"]),
                velocidad_kmh=float(carga.get("velocidad_kmh", 0.0)),
                rumbo_grados=float(carga.get("rumbo_grados", 0.0)),
            )
            await websocket.send_json(
                {
                    "estado": "ok",
                    "viaje_id": viaje.id,
                    "timestamp": viaje.ultima_actualizacion.isoformat(),
                    "gtfs_rt": evento_gtfs,
                }
            )
    except WebSocketDisconnect:
        return
