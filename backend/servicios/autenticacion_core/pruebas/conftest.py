"""Fixtures compartidas para pruebas unitarias e integración del Módulo 01."""

from pathlib import Path
from typing import Any

import fakeredis.aioredis
from httpx import ASGITransport, AsyncClient
from mongomock_motor import AsyncMongoMockClient
import pytest
import pytest_asyncio

from compartido.configuracion import Configuracion
from compartido.infraestructura.almacenamiento_local import AdaptadorAlmacenamientoLocal
from servicios.autenticacion_core.infraestructura.adaptador_wompi import (
    calcular_checksum_evento_wompi,
)
from servicios.autenticacion_core.infraestructura.dependencias import ContenedorCore
from servicios.autenticacion_core.infraestructura.repositorios_mongo import (
    asegurar_indices_core,
)
from servicios.autenticacion_core.main import crear_aplicacion


@pytest.fixture
def configuracion_pruebas(tmp_path: Path) -> Configuracion:
    """Configuración aislada para pruebas con secretos sandbox Wompi."""
    return Configuracion(
        entorno="pruebas",
        jwt_secreto="secreto-jwt-pruebas-busveeret-super-seguro-2026",
        wompi_llave_publica="pub_test_busveeret_123",
        wompi_llave_privada="prv_test_busveeret_123",
        wompi_secreto_eventos="test_events_busveeret_secret",
        wompi_secreto_integridad="test_integrity_busveeret_secret",
        wompi_monto_suscripcion_cop=150000,
        wompi_dias_vigencia_suscripcion=30,
        oauth_modo_pruebas=True,
        almacenamiento_directorio_local=str(tmp_path / "archivos"),
        almacenamiento_url_base="http://pruebas.busveeret.co/archivos",
    )


def construir_payload_webhook_wompi(
    referencia_pago: str,
    estado: str,
    secreto_eventos: str,
    transaccion_id: str = "tx-wompi-sandbox-001",
    monto_centavos: int = 15000000,
    timestamp: int = 1734400000,
    alterar_firma: bool = False,
) -> tuple[dict[str, Any], str]:
    """Construye un payload realista de webhook Wompi sandbox y su checksum válido."""
    payload: dict[str, Any] = {
        "event": "transaction.updated",
        "data": {
            "transaction": {
                "id": transaccion_id,
                "status": estado,
                "reference": referencia_pago,
                "amount_in_cents": monto_centavos,
                "currency": "COP",
            }
        },
        "environment": "test",
        "signature": {
            "properties": [
                "transaction.id",
                "transaction.status",
                "transaction.amount_in_cents",
            ],
            "checksum": "",
        },
        "timestamp": timestamp,
    }
    checksum = calcular_checksum_evento_wompi(payload, secreto_eventos) or ""
    if alterar_firma:
        checksum = "0" * 64
    payload["signature"]["checksum"] = checksum
    return payload, checksum


@pytest_asyncio.fixture
async def contexto_integracion(configuracion_pruebas: Configuracion, tmp_path: Path):
    """Inicializa FastAPI con MongoDB async simulado (Motor) y Redis async simulado."""
    cliente_mongo = AsyncMongoMockClient()
    base_datos = cliente_mongo["busveeret_pruebas"]
    await asegurar_indices_core(base_datos)

    cliente_redis = fakeredis.aioredis.FakeRedis(decode_responses=True)
    almacenamiento = AdaptadorAlmacenamientoLocal(
        directorio_base=str(tmp_path / "certificados"),
        url_base="http://pruebas.busveeret.co/archivos",
    )

    contenedor = ContenedorCore(
        configuracion=configuracion_pruebas,
        base_datos_externa=base_datos,
        cliente_redis_externo=cliente_redis,
        almacenamiento_externo=almacenamiento,
    )
    app = crear_aplicacion(contenedor=contenedor, configuracion=configuracion_pruebas)

    transporte = ASGITransport(app=app)
    async with AsyncClient(transport=transporte, base_url="http://testserver") as cliente_http:
        yield {
            "cliente": cliente_http,
            "contenedor": contenedor,
            "app": app,
            "configuracion": configuracion_pruebas,
        }

    await cliente_redis.aclose()
