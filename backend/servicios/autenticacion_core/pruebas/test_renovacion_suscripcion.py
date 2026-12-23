"""Renovación de la suscripción: pagar antes de tiempo conserva los días restantes."""

from datetime import UTC, datetime, timedelta

import pytest

from compartido.configuracion import Configuracion
from compartido.dominio.roles import EstadoSuscripcionEmpresa
from servicios.autenticacion_core.aplicacion.casos_uso_empresas import (
    IniciarCheckoutWompi,
    ProcesarWebhookWompi,
)
from servicios.autenticacion_core.dominio.entidades import Empresa
from servicios.autenticacion_core.infraestructura.adaptador_wompi import (
    AdaptadorPasarelaWompi,
)
from servicios.autenticacion_core.pruebas.conftest import (
    construir_payload_webhook_wompi,
)
from servicios.autenticacion_core.pruebas.test_casos_uso_unitarios import (
    RepoEmpresasMemoria,
    RepoSuscripcionesMemoria,
)


@pytest.mark.asyncio
@pytest.mark.parametrize(
    ("dias_restantes", "dias_esperados"),
    [(10, 40), (-5, 30), (None, 30)],
    ids=["antes de vencer", "ya vencida", "primer pago"],
)
async def test_renovar_suma_los_dias_que_quedaban(
    configuracion_pruebas: Configuracion,
    dias_restantes: int | None,
    dias_esperados: int,
) -> None:
    repo_empresas = RepoEmpresasMemoria()
    repo_suscripciones = RepoSuscripcionesMemoria()
    dependencias = {
        "repo_empresas": repo_empresas,
        "repo_suscripciones": repo_suscripciones,
        "pasarela_pago": AdaptadorPasarelaWompi(configuracion_pruebas),
        "configuracion": configuracion_pruebas,
    }
    ahora = datetime.now(UTC)
    empresa = Empresa(
        razon_social="Transportes Sur",
        nit="901000222-1",
        codigo_empresa="BUS-SUR001",
        correo="pagos@transur.co",
        telefono="3110000000",
        direccion="Cra 1",
    )
    if dias_restantes is not None:
        empresa.activar_suscripcion(ahora + timedelta(days=dias_restantes))
    await repo_empresas.crear(empresa)

    checkout = await IniciarCheckoutWompi(**dependencias).ejecutar(empresa.id)
    payload, checksum = construir_payload_webhook_wompi(
        referencia_pago=checkout.suscripcion.referencia_pago,
        estado="APPROVED",
        secreto_eventos=configuracion_pruebas.wompi_secreto_eventos,
    )
    await ProcesarWebhookWompi(**dependencias).ejecutar(payload, encabezado_checksum=checksum)

    renovada = await repo_empresas.buscar_por_id(empresa.id)
    assert renovada.estado_suscripcion == EstadoSuscripcionEmpresa.ACTIVA
    diferencia = renovada.suscripcion_vigente_hasta - ahora
    assert abs(diferencia - timedelta(days=dias_esperados)) < timedelta(minutes=1)
