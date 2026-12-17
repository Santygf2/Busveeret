"""Manejadores globales de excepciones de dominio para respuestas HTTP consistentes en español."""

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

from compartido.dominio.excepciones import (
    ErrorAutenticacion,
    ErrorAutorizacion,
    ErrorConflicto,
    ErrorDominio,
    ErrorIntegracionExterna,
    ErrorNoEncontrado,
    ErrorValidacion,
)


def registrar_manejadores_excepciones(app: FastAPI) -> None:
    """Registra la traducción de excepciones de dominio a códigos HTTP estándar."""

    @app.exception_handler(ErrorValidacion)
    async def manejar_validacion(_: Request, exc: ErrorValidacion) -> JSONResponse:
        return JSONResponse(
            status_code=400,
            content={"codigo": exc.codigo, "detalle": exc.mensaje},
        )

    @app.exception_handler(ErrorAutenticacion)
    async def manejar_autenticacion(_: Request, exc: ErrorAutenticacion) -> JSONResponse:
        return JSONResponse(
            status_code=401,
            content={"codigo": exc.codigo, "detalle": exc.mensaje},
        )

    @app.exception_handler(ErrorAutorizacion)
    async def manejar_autorizacion(_: Request, exc: ErrorAutorizacion) -> JSONResponse:
        return JSONResponse(
            status_code=403,
            content={"codigo": exc.codigo, "detalle": exc.mensaje},
        )

    @app.exception_handler(ErrorNoEncontrado)
    async def manejar_no_encontrado(_: Request, exc: ErrorNoEncontrado) -> JSONResponse:
        return JSONResponse(
            status_code=404,
            content={"codigo": exc.codigo, "detalle": exc.mensaje},
        )

    @app.exception_handler(ErrorConflicto)
    async def manejar_conflicto(_: Request, exc: ErrorConflicto) -> JSONResponse:
        return JSONResponse(
            status_code=409,
            content={"codigo": exc.codigo, "detalle": exc.mensaje},
        )

    @app.exception_handler(ErrorIntegracionExterna)
    async def manejar_integracion(_: Request, exc: ErrorIntegracionExterna) -> JSONResponse:
        return JSONResponse(
            status_code=502,
            content={"codigo": exc.codigo, "detalle": exc.mensaje},
        )

    @app.exception_handler(ErrorDominio)
    async def manejar_dominio(_: Request, exc: ErrorDominio) -> JSONResponse:
        return JSONResponse(
            status_code=422,
            content={"codigo": exc.codigo, "detalle": exc.mensaje},
        )
