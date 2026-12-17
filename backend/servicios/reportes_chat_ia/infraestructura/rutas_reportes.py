"""Endpoints REST y WebSocket de reportes colaborativos e incidentes (`/reportes/*`)."""

from fastapi import APIRouter, Depends, WebSocket, WebSocketDisconnect, status

from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT
from servicios.reportes_chat_ia.aplicacion.reportes_incidentes import (
    procesar_posicion_y_reevaluar_reportes,
    reportar_anomalia_conductor,
    reportar_incidente_pasajero,
)
from servicios.reportes_chat_ia.infraestructura.dependencias import (
    ContenedorReportesIA,
    obtener_contenedor,
    obtener_token_actual,
    requerir_roles,
)
from servicios.reportes_chat_ia.infraestructura.esquemas_http import (
    RespuestaReporteIncidente,
    SolicitudPosicionReevaluacion,
    SolicitudReporteConductor,
    SolicitudReportePasajero,
)

router = APIRouter(prefix="/reportes", tags=["Reportes Colaborativos (Waze)"])


@router.post(
    "/conductor",
    response_model=RespuestaReporteIncidente,
    status_code=status.HTTP_201_CREATED,
    summary="Reportar anomalía operativa de Conductor de Bus (activo de inmediato)",
)
async def reportar_conductor_endpoint(
    cuerpo: SolicitudReporteConductor,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_BUS)),
    contenedor: ContenedorReportesIA = Depends(obtener_contenedor),
) -> RespuestaReporteIncidente:
    reporte = await reportar_anomalia_conductor(
        repo=contenedor.repo_reportes,
        difusor=contenedor.difusor,
        conductor_id=datos_token.usuario_id,
        empresa_id=datos_token.empresa_id,
        viaje_bus_id=cuerpo.viaje_bus_id,
        ruta_id=cuerpo.ruta_id,
        tipo_incidente=cuerpo.tipo_incidente,
        latitud=cuerpo.latitud,
        longitud=cuerpo.longitud,
        descripcion=cuerpo.descripcion,
    )
    return RespuestaReporteIncidente.desde_entidad(reporte)


@router.post(
    "/pasajero",
    response_model=RespuestaReporteIncidente,
    status_code=status.HTTP_201_CREATED,
    summary="Reportar incidente colaborativo de Pasajero (validación 5 min / <= 30 m)",
)
async def reportar_pasajero_endpoint(
    cuerpo: SolicitudReportePasajero,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.PASAJERO)),
    contenedor: ContenedorReportesIA = Depends(obtener_contenedor),
) -> RespuestaReporteIncidente:
    reporte = await reportar_incidente_pasajero(
        repo=contenedor.repo_reportes,
        evaluador_gps=contenedor.evaluador_gps,
        difusor=contenedor.difusor,
        pasajero_id=datos_token.usuario_id,
        viaje_bus_id=cuerpo.viaje_bus_id,
        ruta_id=cuerpo.ruta_id,
        tipo_incidente=cuerpo.tipo_incidente,
        latitud=cuerpo.latitud,
        longitud=cuerpo.longitud,
        descripcion=cuerpo.descripcion,
    )
    return RespuestaReporteIncidente.desde_entidad(reporte)


@router.get(
    "/ruta/{ruta_id}",
    response_model=list[RespuestaReporteIncidente],
    summary="Listar alertas activas de incidentes para una ruta de bus",
)
async def listar_alertas_activas_ruta_endpoint(
    ruta_id: str,
    _datos_token: DatosTokenJWT = Depends(obtener_token_actual),
    contenedor: ContenedorReportesIA = Depends(obtener_contenedor),
) -> list[RespuestaReporteIncidente]:
    reportes = await contenedor.repo_reportes.listar_reportes_activos_ruta(ruta_id)
    return [RespuestaReporteIncidente.desde_entidad(r) for r in reportes]


@router.post(
    "/viaje/{viaje_bus_id}/posicion",
    summary="Registrar posición GPS del bus y reevaluar reportes pendientes/activos",
)
async def evaluar_posicion_viaje_endpoint(
    viaje_bus_id: str,
    cuerpo: SolicitudPosicionReevaluacion,
    _datos_token: DatosTokenJWT = Depends(
        requerir_roles(RolUsuario.CONDUCTOR_BUS, RolUsuario.ADMIN_EMPRESA)
    ),
    contenedor: ContenedorReportesIA = Depends(obtener_contenedor),
) -> dict[str, int]:
    return await procesar_posicion_y_reevaluar_reportes(
        repo=contenedor.repo_reportes,
        evaluador_gps=contenedor.evaluador_gps,
        difusor=contenedor.difusor,
        viaje_bus_id=viaje_bus_id,
        latitud=cuerpo.latitud,
        longitud=cuerpo.longitud,
        registrado_en=cuerpo.registrado_en,
    )


@router.websocket("/ws/ruta/{ruta_id}")
async def websocket_alertas_ruta(websocket: WebSocket, ruta_id: str) -> None:
    """Canal WebSocket en tiempo real de incidentes activos/expirados de una ruta."""
    await websocket.accept()
    contenedor: ContenedorReportesIA = websocket.app.state.contenedor
    try:
        async for evento in contenedor.difusor.suscribir_alertas_ruta(ruta_id):
            await websocket.send_json(evento)
    except WebSocketDisconnect:
        return
