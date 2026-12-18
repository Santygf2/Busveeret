"""Aplicación FastAPI del Microservicio 03: Viajes Particulares, Mascotas y Cupos Atómicos."""

from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from compartido.infraestructura.arranque import conectar_dependencias
from compartido.infraestructura.manejadores_error import registrar_manejadores_excepciones
from servicios.viajes_particulares.infraestructura.dependencias import ContenedorParticular
from servicios.viajes_particulares.infraestructura.rutas_mascotas import (
    router as router_mascotas,
)
from servicios.viajes_particulares.infraestructura.rutas_particulares import (
    router as router_particulares,
)
from servicios.viajes_particulares.infraestructura.rutas_reservas import (
    router as router_reservas,
)


def crear_aplicacion_particular(
    contenedor: ContenedorParticular | None = None,
) -> FastAPI:
    """Fábrica de la aplicación FastAPI del Módulo 03 con inyección de dependencias."""
    contenedor_activo = contenedor or ContenedorParticular()

    @asynccontextmanager
    async def ciclo_vida(_app: FastAPI) -> AsyncIterator[None]:
        try:
            await conectar_dependencias(contenedor_activo, "viajes_particulares")
            yield
        finally:
            await contenedor_activo.base_datos.cerrar()
            if contenedor is None:
                await contenedor_activo.redis.cerrar()

    aplicacion = FastAPI(
        title="Busveeret — Servicio de Viajes Particulares y Mascotas",
        description=(
            "Microservicio del Módulo 03: registro de mascotas con carnet de vacunas obligatorio, "
            "publicación de rutas particulares en curso y programadas con política de mascotas, "
            "búsqueda geoespacial con PostGIS y control atómico de cupos en PostgreSQL."
        ),
        version="1.0.0",
        lifespan=ciclo_vida,
        docs_url="/docs",
        redoc_url="/redoc",
    )

    aplicacion.state.contenedor = contenedor_activo

    aplicacion.add_middleware(
        CORSMiddleware,
        allow_origins=contenedor_activo.configuracion.lista_origenes_cors,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    registrar_manejadores_excepciones(aplicacion)

    aplicacion.include_router(router_mascotas)
    aplicacion.include_router(router_particulares)
    aplicacion.include_router(router_reservas)

    @aplicacion.get("/salud", tags=["Salud"], summary="Verificar estado del servicio Particular")
    async def verificar_salud() -> dict[str, str]:
        return {"servicio": "viajes_particulares", "estado": "activo"}

    return aplicacion


app = crear_aplicacion_particular()
