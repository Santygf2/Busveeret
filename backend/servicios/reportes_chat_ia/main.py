"""Aplicación FastAPI del Microservicio 04: Reportes Colaborativos (5 min / 30 m) y Chat IA."""

from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from compartido.infraestructura.arranque import conectar_dependencias
from compartido.infraestructura.manejadores_error import registrar_manejadores_excepciones
from servicios.reportes_chat_ia.infraestructura.dependencias import ContenedorReportesIA
from servicios.reportes_chat_ia.infraestructura.rutas_asistente_ia import (
    router as router_asistente_ia,
)
from servicios.reportes_chat_ia.infraestructura.rutas_reportes import (
    router as router_reportes,
)


def crear_aplicacion_reportes_ia(
    contenedor: ContenedorReportesIA | None = None,
) -> FastAPI:
    """Fábrica de la aplicación FastAPI del Módulo 04 con inyección de dependencias."""
    contenedor_activo = contenedor or ContenedorReportesIA()

    @asynccontextmanager
    async def ciclo_vida(_app: FastAPI) -> AsyncIterator[None]:
        try:
            await conectar_dependencias(contenedor_activo, "reportes_chat_ia")
            yield
        finally:
            await contenedor_activo.base_datos.cerrar()
            if contenedor is None:
                await contenedor_activo.redis.cerrar()

    aplicacion = FastAPI(
        title="Busveeret — Servicio de Reportes Colaborativos y Chat IA",
        description=(
            "Microservicio del Módulo 04: reportes de anomalías de Conductor de Bus en tiempo real, "
            "reportes colaborativos tipo Waze con validación espacio-temporal (5 minutos en radio <= 30 m) "
            "sobre Redis, y Asistente de IA acotado a transporte detrás de puerto hexagonal."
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

    aplicacion.include_router(router_reportes)
    aplicacion.include_router(router_asistente_ia)

    @aplicacion.get(
        "/salud",
        tags=["Salud"],
        summary="Verificar estado del servicio de Reportes y Chat IA",
    )
    async def verificar_salud() -> dict[str, str]:
        return {
            "servicio": "reportes_chat_ia",
            "estado": "activo",
            "proveedor_ia": contenedor_activo.asistente_ia.nombre_proveedor,
        }

    return aplicacion


app = crear_aplicacion_reportes_ia()
