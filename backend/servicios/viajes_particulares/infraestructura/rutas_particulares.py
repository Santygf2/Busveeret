"""Endpoints REST y WebSocket de vehículos y rutas particulares (`/particulares/*`)."""

from urllib.parse import urlencode

from fastapi import APIRouter, Depends, Query, Request, WebSocket, WebSocketDisconnect, status
from fastapi.routing import APIRoute

from compartido.dominio.excepciones import ErrorNoEncontrado
from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT
from servicios.viajes_particulares.aplicacion.rutas_particulares import (
    actualizar_ubicacion_ruta_particular,
    buscar_particulares_compatibles,
    finalizar_ruta_particular,
    iniciar_ruta_programada,
    publicar_ruta_particular,
    registrar_vehiculo_particular,
)
from servicios.viajes_particulares.dominio.entidades import (
    PuntoCoordenada,
    TipoRutaParticular,
)
from servicios.viajes_particulares.infraestructura.dependencias import (
    ContenedorParticular,
    obtener_contenedor,
    obtener_token_actual,
    requerir_roles,
)
from servicios.viajes_particulares.infraestructura.esquemas_http import (
    PuntoCoordenadaHTTP,
    RespuestaFichaParticularCompatible,
    RespuestaRutaParticular,
    RespuestaVehiculoParticular,
    SolicitudActualizarUbicacion,
    SolicitudPublicarRutaParticular,
    SolicitudRegistrarVehiculo,
)
from servicios.viajes_particulares.infraestructura.transacciones_reservas import confirmar_reserva

class RutaConAliasDeDestino(APIRoute):
    """Acepta los parámetros de Flutter sin cambiar la validación ni OpenAPI."""

    def get_route_handler(self):
        manejar = super().get_route_handler()
        if self.name != "buscar_rutas_compatibles_endpoint":
            return manejar

        async def manejar_busqueda(solicitud: Request):
            consulta = solicitud.query_params
            alias = [
                (canonico, consulta[alternativo])
                for canonico, alternativo in (
                    ("destino_lat", "lat_destino"),
                    ("destino_lon", "lon_destino"),
                )
                if canonico not in consulta and alternativo in consulta
            ]
            if alias:
                alcance = {
                    **solicitud.scope,
                    "query_string": urlencode([*consulta.multi_items(), *alias]).encode("ascii"),
                }
                solicitud = Request(alcance, receive=solicitud.receive)
            return await manejar(solicitud)

        return manejar_busqueda


router = APIRouter(
    prefix="/particulares",
    tags=["Rutas y Vehículos Particulares"],
    route_class=RutaConAliasDeDestino,
)


@router.post(
    "/vehiculos",
    response_model=RespuestaVehiculoParticular,
    status_code=status.HTTP_201_CREATED,
    summary="Registrar vehículo de Conductor Particular aprobado",
)
async def registrar_vehiculo_endpoint(
    cuerpo: SolicitudRegistrarVehiculo,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaVehiculoParticular:
    vehiculo = await registrar_vehiculo_particular(
        repo=contenedor.repo_particulares,
        conductor_id=datos_token.usuario_id,
        placa=cuerpo.placa,
        tipo_vehiculo=cuerpo.tipo_vehiculo,
        capacidad_total=cuerpo.capacidad_total,
        foto_url=cuerpo.foto_url,
        nombre_conductor=cuerpo.nombre_conductor,
        foto_conductor_url=cuerpo.foto_conductor_url,
    )
    return RespuestaVehiculoParticular.desde_entidad(vehiculo)


@router.get(
    "/vehiculos",
    response_model=list[RespuestaVehiculoParticular],
    summary="Listar vehículos registrados del Conductor Particular",
)
async def listar_vehiculos_endpoint(
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> list[RespuestaVehiculoParticular]:
    vehiculos = await contenedor.repo_particulares.listar_vehiculos_conductor(
        datos_token.usuario_id
    )
    return [RespuestaVehiculoParticular.desde_entidad(v) for v in vehiculos]


@router.post(
    "/rutas",
    response_model=RespuestaRutaParticular,
    status_code=status.HTTP_201_CREATED,
    summary="Publicar ruta particular en curso o programada",
)
async def publicar_ruta_endpoint(
    cuerpo: SolicitudPublicarRutaParticular,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaRutaParticular:
    ruta = await publicar_ruta_particular(
        repo=contenedor.repo_particulares,
        notificaciones=contenedor.notificaciones,
        conductor_id=datos_token.usuario_id,
        vehiculo_id=cuerpo.vehiculo_id,
        tipo=cuerpo.tipo,
        origen_nombre=cuerpo.origen_nombre,
        destino_nombre=cuerpo.destino_nombre,
        coordenadas=[
            PuntoCoordenada(latitud=p.latitud, longitud=p.longitud)
            for p in cuerpo.coordenadas
        ],
        precio_individual_cop=cuerpo.precio_individual_cop,
        capacidad_ofrecida=cuerpo.capacidad_ofrecida,
        politica_mascotas=cuerpo.politica_mascotas.a_dominio(),
        hora_salida=cuerpo.hora_salida,
        ubicacion_inicial=(
            PuntoCoordenada(
                latitud=cuerpo.ubicacion_inicial.latitud,
                longitud=cuerpo.ubicacion_inicial.longitud,
            )
            if cuerpo.ubicacion_inicial
            else None
        ),
    )
    return RespuestaRutaParticular.desde_entidad(ruta)


@router.get(
    "/rutas/mias",
    response_model=list[RespuestaRutaParticular],
    summary="Listar rutas publicadas por el Conductor Particular",
)
async def listar_mis_rutas_endpoint(
    solo_activas: bool = Query(default=False),
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> list[RespuestaRutaParticular]:
    rutas = await contenedor.repo_particulares.listar_rutas_conductor(
        datos_token.usuario_id, solo_activas=solo_activas
    )
    return [RespuestaRutaParticular.desde_entidad(r) for r in rutas]


@router.get(
    "/rutas/buscar",
    response_model=list[RespuestaFichaParticularCompatible],
    summary="Buscar particulares compatibles por destino, cupos y política de mascotas",
)
async def buscar_rutas_compatibles_endpoint(
    destino_lat: float = Query(..., ge=-90, le=90),
    destino_lon: float = Query(..., ge=-180, le=180),
    cantidad_personas: int = Query(default=1, ge=1, le=20),
    lleva_mascota: bool = Query(default=False),
    mascota_id: str | None = Query(default=None),
    radio_metros: float = Query(default=1500.0, gt=0, le=50000),
    tipo: TipoRutaParticular | None = Query(default=None),
    origen_lat: float | None = Query(default=None, ge=-90, le=90),
    origen_lon: float | None = Query(default=None, ge=-180, le=180),
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.PASAJERO)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> list[RespuestaFichaParticularCompatible]:
    resultados = await buscar_particulares_compatibles(
        repo_particulares=contenedor.repo_particulares,
        repo_mascotas=contenedor.repo_mascotas,
        pasajero_id=datos_token.usuario_id,
        destino_lat=destino_lat,
        destino_lon=destino_lon,
        cantidad_personas=cantidad_personas,
        lleva_mascota=lleva_mascota,
        mascota_id=mascota_id,
        radio_metros=radio_metros,
        tipo=tipo,
        origen_pasajero_lat=origen_lat,
        origen_pasajero_lon=origen_lon,
    )
    return [RespuestaFichaParticularCompatible.desde_resultado(r) for r in resultados]


@router.get(
    "/rutas/{ruta_id}",
    response_model=RespuestaRutaParticular,
    summary="Consultar detalle de una ruta particular",
)
async def obtener_ruta_endpoint(
    ruta_id: str,
    _datos_token: DatosTokenJWT = Depends(obtener_token_actual),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaRutaParticular:
    ruta = await contenedor.repo_particulares.obtener_ruta_por_id(ruta_id)
    if ruta is None:
        raise ErrorNoEncontrado("La ruta particular solicitada no existe.", codigo="RUTA_NO_ENCONTRADA")
    return RespuestaRutaParticular.desde_entidad(ruta)


@router.post(
    "/rutas/{ruta_id}/iniciar",
    response_model=RespuestaRutaParticular,
    summary="Iniciar una ruta programada pasándola a estado en_curso",
)
async def iniciar_ruta_programada_endpoint(
    ruta_id: str,
    ubicacion_inicial: PuntoCoordenadaHTTP | None = None,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaRutaParticular:
    ruta = await iniciar_ruta_programada(
        repo=contenedor.repo_particulares,
        notificaciones=contenedor.notificaciones,
        conductor_id=datos_token.usuario_id,
        ruta_id=ruta_id,
        ubicacion_inicial=(
            PuntoCoordenada(
                latitud=ubicacion_inicial.latitud, longitud=ubicacion_inicial.longitud
            )
            if ubicacion_inicial
            else None
        ),
    )
    return RespuestaRutaParticular.desde_entidad(ruta)


@router.post(
    "/rutas/{ruta_id}/ubicacion",
    response_model=RespuestaRutaParticular,
    summary="Actualizar ubicación GPS en tiempo real de una ruta en curso",
)
async def actualizar_ubicacion_endpoint(
    ruta_id: str,
    cuerpo: SolicitudActualizarUbicacion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaRutaParticular:
    ruta = await actualizar_ubicacion_ruta_particular(
        repo=contenedor.repo_particulares,
        notificaciones=contenedor.notificaciones,
        conductor_id=datos_token.usuario_id,
        ruta_id=ruta_id,
        latitud=cuerpo.latitud,
        longitud=cuerpo.longitud,
    )
    return RespuestaRutaParticular.desde_entidad(ruta)


@router.post(
    "/rutas/{ruta_id}/finalizar",
    summary="Finalizar una ruta particular y cerrar reservas activas",
)
async def finalizar_ruta_endpoint(
    ruta_id: str,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.CONDUCTOR_PARTICULAR)),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> dict[str, object]:
    async with confirmar_reserva(contenedor, ruta_id=ruta_id) as notificaciones:
        ruta, cerradas = await finalizar_ruta_particular(
            repo=contenedor.repo_particulares,
            notificaciones=notificaciones,
            conductor_id=datos_token.usuario_id,
            ruta_id=ruta_id,
        )
    return {
        "ruta": RespuestaRutaParticular.desde_entidad(ruta),
        "reservas_cerradas": cerradas,
    }


@router.websocket("/rutas/ws/{ruta_id}")
async def websocket_ruta_particular(websocket: WebSocket, ruta_id: str) -> None:
    """Canal WebSocket en tiempo real para ubicación y cupos de una ruta particular."""
    await websocket.accept()
    contenedor: ContenedorParticular = websocket.app.state.contenedor
    try:
        async for evento in contenedor.notificaciones.suscribir_ruta(ruta_id):
            await websocket.send_json(evento)
    except WebSocketDisconnect:
        return
