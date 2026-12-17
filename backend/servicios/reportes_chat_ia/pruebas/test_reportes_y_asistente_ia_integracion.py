"""Pruebas de integración del Módulo 04: reportes Waze (5 min / 30 m) y contrato PuertoAsistenteIA."""

from datetime import datetime, timedelta, timezone

import fakeredis.aioredis
import httpx
import pytest
from mongomock_motor import AsyncMongoMockClient

from compartido.configuracion import Configuracion
from compartido.dominio.roles import RolUsuario
from servicios.reportes_chat_ia.infraestructura.dependencias import ContenedorReportesIA
from servicios.reportes_chat_ia.infraestructura.repositorios_mongo import (
    asegurar_indices_reportes,
)
from servicios.reportes_chat_ia.main import crear_aplicacion_reportes_ia


async def _construir_entorno(ia_proveedor: str = "gemini", rate_limit: int = 15):
    config = Configuracion(
        jwt_secreto="secreto_pruebas_modulo_04_busveeret_2026_seguro",
        ia_proveedor=ia_proveedor,
        gemini_api_key="",
        ia_rate_limit_por_minuto=rate_limit,
    )
    cliente_mongo = AsyncMongoMockClient()
    bd = cliente_mongo["busveeret_reportes_ia_test"]
    await asegurar_indices_reportes(bd)

    redis_fake = fakeredis.aioredis.FakeRedis(decode_responses=True)
    contenedor = ContenedorReportesIA(
        configuracion=config,
        base_datos_externa=bd,
        cliente_redis_externo=redis_fake,
    )
    app = crear_aplicacion_reportes_ia(contenedor=contenedor)

    def emitir_token(
        usuario_id: str, rol: RolUsuario, empresa_id: str | None = None
    ) -> dict[str, str]:
        par = contenedor.gestor_jwt.emitir_par_tokens(
            usuario_id=usuario_id,
            roles_habilitados=[rol.value],
            rol_activo=rol.value,
            empresa_id=empresa_id,
        )
        return {"Authorization": f"Bearer {par.token_acceso}"}

    return app, bd, redis_fake, contenedor, emitir_token


@pytest.mark.asyncio
async def test_flujo_reportes_conductor_y_pasajero_5_min_30_m() -> None:
    """Verifica anomalía inmediata de conductor, activación 5 min/30 m, expiración y descarte."""
    app, bd, redis_fake, _contenedor, headers = await _construir_entorno()

    async with httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app),
        base_url="http://testserver",
    ) as cliente:
        h_cond = headers("cond-bus-1", RolUsuario.CONDUCTOR_BUS, empresa_id="emp-1")
        h_pas = headers("pas-1", RolUsuario.PASAJERO)

        # 1. Anomalía de conductor -> activa inmediatamente
        rep_cond = await cliente.post(
            "/reportes/conductor",
            json={
                "viaje_bus_id": "viaje-100",
                "ruta_id": "ruta-circular",
                "tipo_incidente": "trancon_fuerte",
                "latitud": 6.2442,
                "longitud": -75.5812,
                "descripcion": "Trancón fuerte en la Oriental",
            },
            headers=h_cond,
        )
        assert rep_cond.status_code == 201
        assert rep_cond.json()["estado"] == "activo"

        # 2. Reporte de pasajero sobre viaje-200 sin historial -> pendiente_validacion
        t0 = datetime.now(timezone.utc)
        rep_pas = await cliente.post(
            "/reportes/pasajero",
            json={
                "viaje_bus_id": "viaje-200",
                "ruta_id": "ruta-poblado",
                "tipo_incidente": "bus_parado",
                "latitud": 6.2100,
                "longitud": -75.5700,
                "descripcion": "Bus detenido hace rato",
            },
            headers=h_pas,
        )
        assert rep_pas.status_code == 201
        rep_pas_id = rep_pas.json()["id"]
        assert rep_pas.json()["estado"] == "pendiente_validacion"

        # Todavía NO aparece como alerta activa en la ruta
        activas_antes = await cliente.get("/reportes/ruta/ruta-poblado", headers=h_pas)
        assert activas_antes.status_code == 200
        assert activas_antes.json() == []

        # 3. Enviar posiciones durante 5 minutos con deriva GPS (< 30 m) -> activa el reporte
        for minutos, dlat in [(0, 0.0), (2, 0.00005), (5, 0.00008)]:
            ev = await cliente.post(
                "/reportes/viaje/viaje-200/posicion",
                json={
                    "latitud": 6.2100 + dlat,
                    "longitud": -75.5700,
                    "registrado_en": (t0 + timedelta(minutes=minutos, seconds=5)).isoformat(),
                },
                headers=h_cond,
            )
            assert ev.status_code == 200

        activas_despues = await cliente.get("/reportes/ruta/ruta-poblado", headers=h_pas)
        assert activas_despues.status_code == 200
        assert len(activas_despues.json()) == 1
        assert activas_despues.json()[0]["id"] == rep_pas_id
        assert activas_despues.json()[0]["estado"] == "activo"

        # 4. Bus reanuda marcha > 100 m -> el reporte activo expira automáticamente
        ev_reanuda = await cliente.post(
            "/reportes/viaje/viaje-200/posicion",
            json={
                "latitud": 6.2120,  # ~222 m al norte
                "longitud": -75.5700,
                "registrado_en": (t0 + timedelta(minutes=6)).isoformat(),
            },
            headers=h_cond,
        )
        assert ev_reanuda.status_code == 200
        assert ev_reanuda.json()["expirados"] == 1

        # 5. Reporte falso en viaje-300: bus se mueve > 30 m antes de 5 min -> descartado
        rep_falso = await cliente.post(
            "/reportes/pasajero",
            json={
                "viaje_bus_id": "viaje-300",
                "ruta_id": "ruta-norte",
                "tipo_incidente": "choque",
                "latitud": 6.2500,
                "longitud": -75.5600,
            },
            headers=h_pas,
        )
        assert rep_falso.status_code == 201
        falso_id = rep_falso.json()["id"]

        ev_mov = await cliente.post(
            "/reportes/viaje/viaje-300/posicion",
            json={
                "latitud": 6.2506,  # ~66.7 m (> 30 m)
                "longitud": -75.5600,
                "registrado_en": (datetime.now(timezone.utc) + timedelta(seconds=40)).isoformat(),
            },
            headers=h_cond,
        )
        assert ev_mov.status_code == 200
        assert ev_mov.json()["descartados"] == 1

        doc_falso = await bd["reportes_incidentes"].find_one({"_id": falso_id})
        assert doc_falso["estado"] == "descartado"

    await redis_fake.aclose()


@pytest.mark.asyncio
async def test_contrato_asistente_ia_transporte_guardrail_y_cambio_adaptador() -> None:
    """Valida respuestas basadas en paradas reales, rechazo fuera de dominio, rate limit y swap LLM."""
    # Parte A: Adaptador Gemini (inicial)
    app_gemini, bd_gemini, redis_gemini, _, headers_gemini = await _construir_entorno(
        ia_proveedor="gemini", rate_limit=3
    )
    await bd_gemini["rutas_bus"].insert_one(
        {
            "_id": "ruta-101",
            "nombre": "Circular Sur 101",
            "origen": "Envigado",
            "destino": "Estación Poblado",
            "activa": True,
            "paradas": [
                {
                    "nombre": "Parada Parque Envigado",
                    "latitud": 6.1719,
                    "longitud": -75.5863,
                }
            ],
            "geometria": {
                "type": "LineString",
                "coordinates": [[-75.5863, 6.1719], [-75.5700, 6.2100]],
            },
        }
    )

    async with httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app_gemini),
        base_url="http://testserver",
    ) as cliente:
        h_pas = headers_gemini("pas-ia-1", RolUsuario.PASAJERO)

        # 1. Consulta válida de transporte -> usa parada real de MongoDB
        r_ok = await cliente.post(
            "/asistente-ia/consultar",
            json={
                "mensaje": "¿Dónde puedo coger el bus para la estación más cercana?",
                "latitud": 6.1720,
                "longitud": -75.5862,
            },
            headers=h_pas,
        )
        assert r_ok.status_code == 200
        datos_ok = r_ok.json()
        assert datos_ok["es_dominio_transporte"] is True
        assert datos_ok["proveedor"] == "gemini"
        assert "Circular Sur 101" in datos_ok["respuesta"]
        assert len(datos_ok["paradas_recomendadas"]) == 1
        assert datos_ok["paradas_recomendadas"][0]["parada_cercana"] == "Parada Parque Envigado"

        # 2. Consulta fuera de dominio (recetas / programación) -> rechazada
        r_off = await cliente.post(
            "/asistente-ia/consultar",
            json={"mensaje": "Dame una receta fácil de pizza casera"},
            headers=h_pas,
        )
        assert r_off.status_code == 200
        datos_off = r_off.json()
        assert datos_off["es_dominio_transporte"] is False
        assert datos_off["paradas_recomendadas"] == []
        assert "transporte" in datos_off["respuesta"].lower()

        # 3. Rate limiting en Redis (límite = 3 por minuto; esta es la 3ra y la 4ta debe bloquearse)
        r_3 = await cliente.post(
            "/asistente-ia/consultar",
            json={"mensaje": "¿Qué bus pasa cerca?"},
            headers=h_pas,
        )
        assert r_3.status_code == 200

        r_4 = await cliente.post(
            "/asistente-ia/consultar",
            json={"mensaje": "¿Qué bus pasa cerca?"},
            headers=h_pas,
        )
        assert r_4.status_code == 409
        assert r_4.json()["codigo"] == "LIMITE_CONSULTAS_IA_EXCEDIDO"

        # 4. Verificar OpenAPI y /salud en español
        salud = await cliente.get("/salud")
        assert salud.status_code == 200
        assert salud.json()["proveedor_ia"] == "gemini"
        openapi = await cliente.get("/openapi.json")
        assert "/reportes/conductor" in openapi.json()["paths"]
        assert "/reportes/pasajero" in openapi.json()["paths"]
        assert "/asistente-ia/consultar" in openapi.json()["paths"]

    await redis_gemini.aclose()

    # Parte B: Cambio transparente a adaptador Open Source (`ollama_opensource`)
    app_ollama, bd_ollama, redis_ollama, _, headers_ollama = await _construir_entorno(
        ia_proveedor="ollama_opensource"
    )
    await bd_ollama["rutas_bus"].insert_one(
        {
            "_id": "ruta-202",
            "nombre": "Expreso Norte 202",
            "origen": "Bello",
            "destino": "Centro",
            "activa": True,
            "paradas": [
                {"nombre": "Estación Niquía", "latitud": 6.3370, "longitud": -75.5440}
            ],
            "geometria": {
                "type": "LineString",
                "coordinates": [[-75.5440, 6.3370], [-75.5650, 6.2500]],
            },
        }
    )

    async with httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app_ollama),
        base_url="http://testserver",
    ) as cliente_os:
        h_os = headers_ollama("pas-ia-2", RolUsuario.PASAJERO)
        r_os = await cliente_os.post(
            "/asistente-ia/consultar",
            json={
                "mensaje": "¿Dónde tomo el bus hacia el centro?",
                "latitud": 6.3371,
                "longitud": -75.5441,
            },
            headers=h_os,
        )
        assert r_os.status_code == 200
        assert r_os.json()["proveedor"] == "ollama_opensource"
        assert r_os.json()["es_dominio_transporte"] is True
        assert "Expreso Norte 202" in r_os.json()["respuesta"]

    await redis_ollama.aclose()
