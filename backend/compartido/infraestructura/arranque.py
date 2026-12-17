"""Validación del entorno antes de aceptar solicitudes."""

import asyncio
from urllib.parse import urlsplit

from compartido.configuracion import Configuracion


def validar_entorno(cfg: Configuracion, servicio: str) -> None:
    produccion = cfg.entorno.strip().lower() in {"produccion", "producción", "production", "prod"}
    if not produccion:
        return
    errores = []
    if cfg.modo_memoria:
        errores.append("MODO_MEMORIA")
    bd = urlsplit(cfg.database_url or "")
    if bd.scheme not in {"postgres", "postgresql"} or not bd.hostname or not bd.password or (
        bd.password in {"busveeret_local", "contrasena", "REEMPLAZAR"}
    ):
        errores.append("DATABASE_URL")
    redis = urlsplit(cfg.redis_url)
    if redis.scheme not in {"redis", "rediss"} or redis.hostname in {None, "localhost"}:
        errores.append("REDIS_URL")
    if len(cfg.jwt_secreto) < 32 or any(
        texto in cfg.jwt_secreto.lower() for texto in ("cambiar-", "reemplazar")
    ):
        errores.append("JWT_SECRETO")
    if cfg.jwt_algoritmo != "HS256":
        errores.append("JWT_ALGORITMO")
    if servicio in {"autenticacion_core", "viajes_particulares"}:
        nombre, url = (
            ("ALMACENAMIENTO_URL_BASE", cfg.almacenamiento_url_base)
            if servicio == "autenticacion_core" else
            ("ALMACENAMIENTO_URL_BASE_MASCOTAS", cfg.almacenamiento_url_base_mascotas)
        )
        if urlsplit(url).scheme != "https" or not urlsplit(url).hostname:
            errores.append(nombre)
        if cfg.almacenamiento_proveedor != "local":
            errores.append("ALMACENAMIENTO_PROVEEDOR")
    if not cfg.lista_origenes_cors or any(
        urlsplit(origen).scheme != "https" or not urlsplit(origen).netloc
        for origen in cfg.lista_origenes_cors
    ):
        errores.append("CORS_ORIGENES")
    if servicio == "autenticacion_core":
        if cfg.oauth_modo_pruebas:
            errores.append("OAUTH_MODO_PRUEBAS")
        if cfg.oauth_google_client_id and not cfg.oauth_google_client_id.endswith(".apps.googleusercontent.com"):
            errores.append("OAUTH_GOOGLE_CLIENT_ID")
        if cfg.otp_modo_entrega != "smtp":
            errores.append("OTP_MODO_ENTREGA")
        if cfg.wompi_habilitado and not cfg.wompi_verificar_transaccion:
            errores.append("WOMPI_VERIFICAR_TRANSACCION")
    if errores:
        raise RuntimeError("Configuración de producción inválida: " + ", ".join(errores))


async def conectar_dependencias(contenedor, servicio: str) -> None:
    cfg = contenedor.configuracion
    validar_entorno(cfg, servicio)
    try:
        await asyncio.wait_for(contenedor.base_datos.conectar(), timeout=15)
    except RuntimeError as error:
        if str(error).startswith(("Aplica backend/", "Configura DATABASE_URL")):
            raise
        raise RuntimeError("Verifica DATABASE_URL y el esquema PostgreSQL.") from None
    except Exception:
        raise RuntimeError("No se pudo conectar a PostgreSQL. Verifica DATABASE_URL.") from None
    try:
        await asyncio.wait_for(contenedor.redis.cliente.ping(), timeout=8)
    except Exception:
        raise RuntimeError("No se pudo conectar a Redis. Verifica REDIS_URL.") from None
