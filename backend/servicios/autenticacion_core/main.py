"""Punto de entrada FastAPI del Microservicio 01: Autenticación Multi-rol, Empresas Wompi y SuperAdmin."""

from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from compartido.configuracion import Configuracion, obtener_configuracion
from compartido.infraestructura.manejadores_error import registrar_manejadores_excepciones
from servicios.autenticacion_core.infraestructura.dependencias import ContenedorCore
from servicios.autenticacion_core.infraestructura.esquemas_http import SaludRespuesta
from servicios.autenticacion_core.infraestructura.repositorios_mongo import (
    asegurar_indices_core,
)
from servicios.autenticacion_core.infraestructura.routers import (
    autenticacion,
    empresas,
    superadmin,
)


def crear_aplicacion(
    contenedor: ContenedorCore | None = None,
    configuracion: Configuracion | None = None,
) -> FastAPI:
    """Construye la aplicación FastAPI con OpenAPI en español e inyección de dependencias."""
    cfg = configuracion or (contenedor.configuracion if contenedor else obtener_configuracion())
    contenedor_activo = contenedor or ContenedorCore(configuracion=cfg)

    @asynccontextmanager
    async def ciclo_vida(app: FastAPI) -> AsyncIterator[None]:
        await asegurar_indices_core(contenedor_activo.mongo.base_datos)
        yield
        if contenedor is None:
            contenedor_activo.mongo.cerrar()
            await contenedor_activo.redis.cerrar()

    app = FastAPI(
        title="Busveeret — API Core, Autenticación Multi-rol, Wompi y SuperAdmin",
        description=(
            "Microservicio hexagonal del Módulo 01 de Busveeret. "
            "Gestiona cuentas multi-rol (Pasajero, Conductor Particular, Conductor de Bus, "
            "Administrador de Empresa y SuperAdmin), suscripciones B2B en Wompi (COP) "
            "y aprobaciones documentales."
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

    app.include_router(autenticacion.router)
    app.include_router(empresas.router)
    app.include_router(superadmin.router)

    @app.get("/salud", response_model=SaludRespuesta, tags=["Salud"], summary="Verificar salud del servicio")
    async def verificar_salud() -> SaludRespuesta:
        return SaludRespuesta(
            servicio="autenticacion_core",
            estado="activo",
            detalles={"entorno": cfg.entorno},
        )

    return app


app = crear_aplicacion()
