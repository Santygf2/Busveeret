"""Endpoints REST y WebSocket de reservas y cupos atómicos (`/particulares/reservas`)."""

from fastapi import APIRouter, Depends, Query, WebSocket, WebSocketDisconnect, status

from compartido.dominio.excepciones import ErrorAutorizacion, ErrorNoEncontrado
from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT
from servicios.viajes_particulares.aplicacion.reservas_particulares import (
    aceptar_reserva_particular,
    cancelar_reserva_particular,
    rechazar_reserva_particular,
    registrar_descenso_pasajero,
    solicitar_reserva_particular,
)
from servicios.viajes_particulares.infraestructura.dependencias import (
    ContenedorParticular,
    obtener_contenedor,
    requerir_roles,
)
from servicios.viajes_particulares.infraestructura.esquemas_http import (
    RespuestaAccionReserva,
    RespuestaReservaParticular,
    SolicitudReservaParticularHTTP,
)
from servicios.viajes_particulares.infraestructura.transacciones_reservas import confirmar_reserva

router = APIRouter(prefix="/particulares/reservas", tags=["Reservas y Cupos Particulares"])


@router.post(
    "",
    response_model=RespuestaReservaParticular,
    status_code=status.HTTP_201_CREATED,
    summary="Solicitar cupos en una ruta particular (en curso o programada)",
)
async def solicitar_reserva_endpoint(
    cuerpo: SolicitudReservaParticularHTTP,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.PASAJERO)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaReservaParticular:
    async with confirmar_reserva(contenedor, ruta_id=cuerpo.ruta_id) as notificaciones:
        reserva = await solicitar_reserva_particular(
            repo_particulares=contenedor.repo_particulares,
            repo_mascotas=contenedor.repo_mascotas,
            notificaciones=notificaciones,
            pasajero_id=datos_token.usuario_id,
            ruta_id=cuerpo.ruta_id,
            cantidad_personas=cuerpo.cantidad_personas,
            lleva_mascota=cuerpo.lleva_mascota,
            mascota_id=cuerpo.mascota_id,
            nota_pasajero=cuerpo.nota_pasajero,
        )
    return RespuestaReservaParticular.desde_entidad(reserva)


@router.get(
    "/mias",
    response_model=list[RespuestaReservaParticular],
    summary="Listar reservas realizadas por el pasajero autenticado",
)
async def listar_mis_reservas_endpoint(
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.PASAJERO)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> list[RespuestaReservaParticular]:
    reservas = await contenedor.repo_particulares.listar_reservas_por_pasajero(
        datos_token.usuario_id
    )
    return [RespuestaReservaParticular.desde_entidad(r) for r in reservas]


@router.get(
    "/ruta/{ruta_id}",
    response_model=list[RespuestaReservaParticular],
    summary="Listar solicitudes y reservas de una ruta del Conductor Particular",
)
async def listar_reservas_ruta_endpoint(
    ruta_id: str,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> list[RespuestaReservaParticular]:
    ruta = await contenedor.repo_particulares.obtener_ruta_por_id(ruta_id)
    if ruta is None:
        raise ErrorNoEncontrado("La ruta particular no existe.", codigo="RUTA_NO_ENCONTRADA")
    if ruta.conductor_id != datos_token.usuario_id:
        raise ErrorAutorizacion("No puedes consultar las reservas de una ruta de otro conductor.")
    reservas = await contenedor.repo_particulares.listar_reservas_por_ruta(ruta_id)
    return [RespuestaReservaParticular.desde_entidad(r) for r in reservas]


@router.post(
    "/{reserva_id}/aceptar",
    response_model=RespuestaAccionReserva,
    summary="Aceptar solicitud descontando atómicamente los cupos en MongoDB",
)
async def aceptar_reserva_endpoint(
    reserva_id: str,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaAccionReserva:
    async with confirmar_reserva(contenedor, reserva_id=reserva_id) as notificaciones:
        reserva, ruta = await aceptar_reserva_particular(
            repo_particulares=contenedor.repo_particulares,
            notificaciones=notificaciones,
            conductor_id=datos_token.usuario_id,
            reserva_id=reserva_id,
        )
    return RespuestaAccionReserva(
        reserva=RespuestaReservaParticular.desde_entidad(reserva),
        cupos_disponibles_ruta=ruta.cupos_disponibles,
    )


@router.post(
    "/{reserva_id}/rechazar",
    response_model=RespuestaReservaParticular,
    summary="Rechazar una solicitud pendiente sin alterar cupos",
)
async def rechazar_reserva_endpoint(
    reserva_id: str,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaReservaParticular:
    reserva = await rechazar_reserva_particular(
        repo_particulares=contenedor.repo_particulares,
        notificaciones=contenedor.notificaciones,
        conductor_id=datos_token.usuario_id,
        reserva_id=reserva_id,
    )
    return RespuestaReservaParticular.desde_entidad(reserva)


@router.post(
    "/{reserva_id}/cancelar",
    response_model=RespuestaAccionReserva,
    summary="Cancelar una reserva (pasajero o conductor) liberando cupos si estaba aceptada",
)
async def cancelar_reserva_endpoint(
    reserva_id: str,
    datos_token: DatosTokenJWT = Depends(
        requerir_roles(RolUsuario.PASAJERO, RolUsuario.CONDUCTOR_PARTICULAR)
    ),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaAccionReserva:
    async with confirmar_reserva(contenedor, reserva_id=reserva_id) as notificaciones:
        reserva, ruta = await cancelar_reserva_particular(
            repo_particulares=contenedor.repo_particulares,
            notificaciones=notificaciones,
            usuario_id=datos_token.usuario_id,
            reserva_id=reserva_id,
        )
    return RespuestaAccionReserva(
        reserva=RespuestaReservaParticular.desde_entidad(reserva),
        cupos_disponibles_ruta=ruta.cupos_disponibles if ruta else None,
    )


@router.post(
    "/{reserva_id}/descenso",
    response_model=RespuestaAccionReserva,
    summary="Registrar descenso del pasajero liberando atómicamente los cupos ocupados",
)
async def registrar_descenso_endpoint(
    reserva_id: str,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaAccionReserva:
    async with confirmar_reserva(contenedor, reserva_id=reserva_id) as notificaciones:
        reserva, ruta = await registrar_descenso_pasajero(
            repo_particulares=contenedor.repo_particulares,
            notificaciones=notificaciones,
            conductor_id=datos_token.usuario_id,
            reserva_id=reserva_id,
        )
    return RespuestaAccionReserva(
        reserva=RespuestaReservaParticular.desde_entidad(reserva),
        cupos_disponibles_ruta=ruta.cupos_disponibles if ruta else None,
    )


@router.websocket("/ws/notificaciones")
async def websocket_notificaciones_usuario(
    websocket: WebSocket,
    token: str = Query(..., description="Token JWT de acceso del usuario."),
) -> None:
    """Canal WebSocket en tiempo real de solicitudes, aceptaciones, rechazos y descensos."""
    contenedor: ContenedorParticular = websocket.app.state.contenedor
    try:
        datos = contenedor.gestor_jwt.decodificar_token(token, tipo_esperado="acceso")
    except Exception:
        await websocket.close(code=1008)
        return

    await websocket.accept()
    try:
        async for evento in contenedor.notificaciones.suscribir_usuario(datos.usuario_id):
            await websocket.send_json(evento)
    except WebSocketDisconnect:
        return
