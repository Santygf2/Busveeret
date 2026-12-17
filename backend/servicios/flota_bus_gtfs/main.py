"""Punto de entrada FastAPI del Microservicio 02: Flota de Buses, GTFS-RT, OSRM/Valhalla y WebSockets."""

from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from compartido.infraestructura.arranque import conectar_dependencias
from compartido.infraestructura.arranque import conectar_dependencias
from compartido.configuracion import Configuracion, obtener_configuracion
from compartido.infraestructura.manejadores_error import registrar_manejadores_excepciones
from servicios.flota_bus_gtfs.infraestructura.dependencias import ContenedorFlota
from servicios.flota_bus_gtfs.infraestructura.routers import (
    conductor_bus,
    flota_empresa,
    pasajero_buses,
)


def crear_aplicacion(
    contenedor: ContenedorFlota | None = None,
    configuracion: Configuracion | None = None,
) -> FastAPI:
    """Construye la aplicación FastAPI del Módulo 02 con OpenAPI en español."""
    cfg = configuracion or (contenedor.configuracion if contenedor else obtener_configuracion())
    contenedor_activo = contenedor or ContenedorFlota(configuracion=cfg)

    @asynccontextmanager
    async def ciclo_vida(app: FastAPI) -> AsyncIterator[None]:
        try:
            await conectar_dependencias(contenedor_activo, "flota_bus_gtfs")
            yield
        finally:
            await contenedor_activo.base_datos.cerrar()
            if contenedor is None:
                await contenedor_activo.redis.cerrar()

    app = FastAPI(
        title="Busveeret — API Flota de Buses, GTFS-RT y Tiempo Real",
        description=(
            "Microservicio hexagonal del Módulo 02 de Busveeret. "
            "Gestiona conductores y turnos, rutas habituales/desvíos, paradas opcionales, "
            "telemetría GPS GTFS-Realtime vía Redis Pub/Sub + WebSockets y cálculo de ETA con OSRM/Valhalla."
        ),
        version="1.0.0",
        lifespan=ciclo_vida,
        docs_url="/docs",
        redoc_url="/redoc",
        openapi_url="/openapi.json",
    )

    app.state.contenedor = contenedor_activo

    app.add_middleware(
        CORSMiddleware,
        allow_origins=cfg.lista_origenes_cors,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    registrar_manejadores_excepciones(app)

    app.include_router(flota_empresa.router)
    app.include_router(conductor_bus.router)
    app.include_router(pasajero_buses.router)

    @app.get("/salud", tags=["Salud"], summary="Verificar salud del servicio de flota")
    async def verificar_salud() -> dict[str, str]:
        return {"servicio": "flota_bus_gtfs", "estado": "activo", "motor_ruteo": cfg.ruteo_motor}

    return app


app = crear_aplicacion()
