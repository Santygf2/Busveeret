"""Router REST y WebSocket de Pasajero Bus (`/pasajero/buses`, `/pasajero/buses/ws`)."""

import asyncio
from typing import Any

from fastapi import APIRouter, Depends, Query, WebSocket, WebSocketDisconnect

from servicios.flota_bus_gtfs.aplicacion.casos_uso_pasajero import (
    BuscarBusesPorDestino,
    FichaBusEnVivo,
    ObtenerFeedsGTFS,
    ObtenerFichaBusActivo,
)
from servicios.flota_bus_gtfs.infraestructura.adaptador_redis_pubsub import (
    AdaptadorRedisTiempoReal,
)
from servicios.flota_bus_gtfs.infraestructura.dependencias import (
    ContenedorFlota,
    obtener_contenedor,
)
from servicios.flota_bus_gtfs.infraestructura.esquemas_http import (
    ETARespuesta,
    FichaBusEnVivoRespuesta,
)
from servicios.flota_bus_gtfs.infraestructura.routers.flota_empresa import (
    mapear_parada,
    mapear_viaje,
)

router = APIRouter(prefix="/pasajero/buses", tags=["Seguimiento de Buses (Pasajero)"])


def mapear_ficha(f: FichaBusEnVivo) -> FichaBusEnVivoRespuesta:
    return FichaBusEnVivoRespuesta(
        viaje=mapear_viaje(f.viaje),
        ruta_id=f.ruta.id,
        nombre_ruta=f.ruta.nombre,
        origen=f.ruta.origen,
        destino=f.ruta.destino,
        tarifa_cop=f.ruta.tarifa_cop,
        nombre_empresa=f.nombre_empresa,
        usa_paradas=f.ruta.usa_paradas,
        paradas=[mapear_parada(p) for p in f.paradas_vigentes],
        geometria_vigente=f.geometria_vigente,
        tiene_desvio_activo=f.tiene_desvio_activo,
        motivo_desvio=f.motivo_desvio,
        eta=ETARespuesta(
            distancia_metros=f.eta.distancia_metros,
            duracion_segundos=f.eta.duracion_segundos,
            eta_minutos=f.eta.eta_minutos,
            motor_utilizado=f.eta.motor_utilizado,
            umbral_alerta_voz=f.eta.umbral_alerta_voz,
        ),
    )


@router.get(
    "/buscar",
    response_model=list[FichaBusEnVivoRespuesta],
    summary="Buscar buses activos en vivo cuya ruta pasa por el destino del pasajero",
    description=(
        "Filtra rutas compatibles mediante consulta geoespacial `2dsphere`, calcula el ETA "
        "con OSRM/Valhalla y sugiere el umbral de alerta de voz (5, 3 o 1 min)."
    ),
)
async def buscar_buses_por_destino(
    lat_pasajero: float = Query(..., ge=-90.0, le=90.0, description="Latitud actual del pasajero."),
    lon_pasajero: float = Query(..., ge=-180.0, le=180.0, description="Longitud actual del pasajero."),
    lat_destino: float = Query(..., ge=-90.0, le=90.0, description="Latitud del destino deseado."),
    lon_destino: float = Query(..., ge=-180.0, le=180.0, description="Longitud del destino deseado."),
    radio_metros: float = Query(default=800.0, gt=0.0, le=5000.0),
    texto_destino: str | None = Query(default=None, description="Texto opcional del destino."),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> list[FichaBusEnVivoRespuesta]:
    caso_uso = BuscarBusesPorDestino(
        repo_flota=contenedor.repo_flota,
        calculador_eta=contenedor.calculador_eta,
    )
    fichas = await caso_uso.ejecutar(
        lat_pasajero=lat_pasajero,
        lon_pasajero=lon_pasajero,
        lat_destino=lat_destino,
        lon_destino=lon_destino,
        radio_metros=radio_metros,
        texto_destino=texto_destino,
    )
    return [mapear_ficha(f) for f in fichas]


@router.get(
    "/gtfs-rt",
    summary="Feed GTFS-Realtime (`VehiclePositions`) de todos los buses activos",
)
async def obtener_gtfs_realtime(
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> dict[str, Any]:
    caso_uso = ObtenerFeedsGTFS(contenedor.repo_flota, contenedor.exportador_gtfs)
    return await caso_uso.obtener_gtfs_realtime()


@router.get(
    "/{viaje_id}",
    response_model=FichaBusEnVivoRespuesta,
    summary="Consultar ficha detallada de un bus seleccionado en el mapa",
)
async def obtener_ficha_bus(
    viaje_id: str,
    lat_pasajero: float = Query(..., ge=-90.0, le=90.0),
    lon_pasajero: float = Query(..., ge=-180.0, le=180.0),
    contenedor: ContenedorFlota = Depends(obtener_contenedor),
) -> FichaBusEnVivoRespuesta:
    caso_uso = ObtenerFichaBusActivo(
        repo_flota=contenedor.repo_flota,
        calculador_eta=contenedor.calculador_eta,
    )
    ficha = await caso_uso.ejecutar(
        viaje_id=viaje_id,
        lat_pasajero=lat_pasajero,
        lon_pasajero=lon_pasajero,
    )
    return mapear_ficha(ficha)


@router.websocket("/ws")
async def websocket_pasajero_buses(
    websocket: WebSocket,
    ruta_ids: str = Query(..., description="IDs de rutas separados por coma (ej. `ruta1,ruta2`)."),
) -> None:
    """WebSocket en tiempo real para pasajeros suscrito vía Redis Pub/Sub a `ruta:{ruta_id}`."""
    contenedor: ContenedorFlota = websocket.app.state.contenedor
    ids_limpios = [r.strip() for r in ruta_ids.split(",") if r.strip()]
    if not ids_limpios:
        await websocket.close(code=4400)
        return

    await websocket.accept()
    canales = [AdaptadorRedisTiempoReal.canal_ruta(rid) for rid in ids_limpios]
    try:
        async for evento in contenedor.publicador_tiempo_real.suscribir_canales(canales):
            await websocket.send_json(evento)
    except (WebSocketDisconnect, asyncio.CancelledError):
        return
