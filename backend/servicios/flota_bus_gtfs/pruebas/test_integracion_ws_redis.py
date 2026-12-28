"""5.2 Pruebas de integración WebSocket + Redis Pub/Sub en modo memoria con múltiples buses y pasajeros."""

import asyncio

import fakeredis.aioredis
from fastapi.testclient import TestClient
from httpx import ASGITransport, AsyncClient
from compartido.infraestructura.persistencia import BaseDatosMemoria
from pydantic import ValidationError
import pytest
import pytest_asyncio

from compartido.configuracion import Configuracion
from compartido.dominio.roles import RolUsuario
from servicios.flota_bus_gtfs.dominio.entidades import ParadaBus
from servicios.flota_bus_gtfs.infraestructura.adaptador_redis_pubsub import (
    AdaptadorRedisTiempoReal,
)
from servicios.flota_bus_gtfs.infraestructura.dependencias import ContenedorFlota
from servicios.flota_bus_gtfs.infraestructura.esquemas_http import ConfigurarDesvioPeticion
from servicios.flota_bus_gtfs.infraestructura.routers.flota_empresa import mapear_parada
from servicios.flota_bus_gtfs.main import crear_aplicacion


@pytest.fixture
def configuracion_flota() -> Configuracion:
    return Configuracion(
        entorno="pruebas",
        jwt_secreto="secreto-jwt-pruebas-flota-busveeret-2026",
        ruteo_motor="osrm",
        ruteo_url_base="http://127.0.0.1:59999",  # fuerza fallback local determinista en tests
        ruteo_usar_fallback_local=True,
    )


@pytest_asyncio.fixture
async def contexto_flota(configuracion_flota: Configuracion):
    base_datos = BaseDatosMemoria()

    # Sembrar empresa de ejemplo en colección compartida `empresas`
    empresa_id = "empresa-cali-001"
    await base_datos["empresas"].insertar(
        {"id": empresa_id, "razon_social": "Transportes Cali Express S.A.S."}
    )

    cliente_redis = fakeredis.aioredis.FakeRedis(decode_responses=True)
    contenedor = ContenedorFlota(
        configuracion=configuracion_flota,
        base_datos_externa=base_datos,
        cliente_redis_externo=cliente_redis,
    )
    app = crear_aplicacion(contenedor=contenedor, configuracion=configuracion_flota)

    token_admin = contenedor.gestor_jwt.emitir_par_tokens(
        usuario_id="admin-emp-1",
        roles_habilitados=[RolUsuario.ADMIN_EMPRESA.value],
        rol_activo=RolUsuario.ADMIN_EMPRESA.value,
        empresa_id=empresa_id,
    ).token_acceso

    transporte = ASGITransport(app=app)
    async with AsyncClient(transport=transporte, base_url="http://testserver") as cliente_http:
        yield {
            "cliente": cliente_http,
            "contenedor": contenedor,
            "app": app,
            "empresa_id": empresa_id,
            "token_admin": token_admin,
            "base_datos": base_datos,
            "redis": cliente_redis,
        }

    await cliente_redis.aclose()


@pytest.mark.asyncio
async def test_contrato_openapi_flota(contexto_flota) -> None:
    base_datos = contexto_flota["base_datos"]
    cliente = contexto_flota["cliente"]


    resp_openapi = await cliente.get("/openapi.json")
    assert resp_openapi.status_code == 200
    rutas = resp_openapi.json()["paths"]
    assert "/flota/conductores" in rutas
    assert "/flota/rutas" in rutas
    assert "/conductor-bus/viaje/iniciar" in rutas
    assert "/pasajero/buses/buscar" in rutas


@pytest.mark.asyncio
async def test_flujo_completo_multiples_buses_desvio_eta_gtfs_y_redis_pubsub(
    contexto_flota,
) -> None:
    cliente = contexto_flota["cliente"]
    contenedor = contexto_flota["contenedor"]
    empresa_id = contexto_flota["empresa_id"]
    token_admin = contexto_flota["token_admin"]
    headers_admin = {"Authorization": f"Bearer {token_admin}"}

    # 1. Crear 2 conductores con turno amplio 00:00 - 23:59
    r_c1 = await cliente.post(
        "/flota/conductores",
        headers=headers_admin,
        json={
            "cedula": "1001",
            "nombre": "Conductor Uno",
            "horarios_turno": [{"hora_inicio": "00:00", "hora_fin": "23:59"}],
        },
    )
    r_c2 = await cliente.post(
        "/flota/conductores",
        headers=headers_admin,
        json={
            "cedula": "1002",
            "nombre": "Conductor Dos",
            "horarios_turno": [{"hora_inicio": "00:00", "hora_fin": "23:59"}],
        },
    )
    assert r_c1.status_code == 201 and r_c2.status_code == 201
    c1_id = r_c1.json()["id"]
    c2_id = r_c2.json()["id"]

    # 2. Crear Ruta 1 (con paradas obligatorias) y Ruta 2 (sin paradas, libre abordaje)
    r_ruta1 = await cliente.post(
        "/flota/rutas",
        headers=headers_admin,
        json={
            "nombre": "Ruta Sur Express",
            "origen": "Centro Cali",
            "destino": "Universidades",
            "tarifa_cop": 2900,
            "geometria": {
                "type": "LineString",
                "coordinates": [[-76.532, 3.451], [-76.533, 3.410], [-76.533, 3.375]],
            },
            "duracion_estimada_min": 40,
            "usa_paradas": True,
            "paradas": [
                {"nombre": "Parada Parque", "latitud": 3.410, "longitud": -76.533, "orden": 1},
                {"nombre": "Parada Universidades", "latitud": 3.375, "longitud": -76.533, "orden": 2},
            ],
        },
    )
    r_ruta2 = await cliente.post(
        "/flota/rutas",
        headers=headers_admin,
        json={
            "nombre": "Ruta Sur Alterna",
            "origen": "Norte Cali",
            "destino": "Universidades",
            "tarifa_cop": 3100,
            "geometria": {
                "type": "LineString",
                "coordinates": [[-76.528, 3.465], [-76.531, 3.420], [-76.533, 3.376]],
            },
            "duracion_estimada_min": 45,
            "usa_paradas": False,
            "paradas": [],
        },
    )
    assert r_ruta1.status_code == 201 and r_ruta2.status_code == 201
    ruta1_id = r_ruta1.json()["id"]
    ruta2_id = r_ruta2.json()["id"]

    # Tokens JWT para ambos conductores
    tok_c1 = contenedor.gestor_jwt.emitir_par_tokens(
        usuario_id=c1_id,
        roles_habilitados=[RolUsuario.CONDUCTOR_BUS.value],
        rol_activo=RolUsuario.CONDUCTOR_BUS.value,
        empresa_id=empresa_id,
    ).token_acceso
    tok_c2 = contenedor.gestor_jwt.emitir_par_tokens(
        usuario_id=c2_id,
        roles_habilitados=[RolUsuario.CONDUCTOR_BUS.value],
        rol_activo=RolUsuario.CONDUCTOR_BUS.value,
        empresa_id=empresa_id,
    ).token_acceso

    # 3. Ambos conductores inician viaje
    r_v1 = await cliente.post(
        "/conductor-bus/viaje/iniciar",
        headers={"Authorization": f"Bearer {tok_c1}"},
        json={"ruta_id": ruta1_id, "latitud_inicial": 3.445, "longitud_inicial": -76.532},
    )
    r_v2 = await cliente.post(
        "/conductor-bus/viaje/iniciar",
        headers={"Authorization": f"Bearer {tok_c2}"},
        json={"ruta_id": ruta2_id, "latitud_inicial": 3.412, "longitud_inicial": -76.533},
    )
    assert r_v1.status_code == 201 and r_v2.status_code == 201
    viaje1_id = r_v1.json()["id"]

    # 4. Tablero empresa muestra 2/2 conductores en ruta
    r_tab = await cliente.get("/flota/tablero", headers=headers_admin)
    assert r_tab.status_code == 200
    assert r_tab.json()["total_conductores"] == 2
    assert r_tab.json()["conductores_en_ruta"] == 2

    # 5. Suscriptores Redis Pub/Sub (simulando 2 pasajeros + dashboard empresa) reciben telemetría
    recibidos_ruta1: list[dict] = []
    recibidos_empresa: list[dict] = []

    async def escuchar_un_mensaje(canales: list[str], destino: list[dict]) -> None:
        async for ev in contenedor.publicador_tiempo_real.suscribir_canales(canales):
            destino.append(ev)
            break

    tarea_pasajero = asyncio.create_task(
        escuchar_un_mensaje([AdaptadorRedisTiempoReal.canal_ruta(ruta1_id)], recibidos_ruta1)
    )
    tarea_empresa = asyncio.create_task(
        escuchar_un_mensaje([AdaptadorRedisTiempoReal.canal_empresa(empresa_id)], recibidos_empresa)
    )
    await asyncio.sleep(0.05)

    r_tel = await cliente.post(
        "/conductor-bus/viaje/telemetria",
        headers={"Authorization": f"Bearer {tok_c1}"},
        json={"latitud": 3.415, "longitud": -76.533, "velocidad_kmh": 30.0, "rumbo_grados": 180.0},
    )
    assert r_tel.status_code == 200

    await asyncio.wait_for(asyncio.gather(tarea_pasajero, tarea_empresa), timeout=3.0)
    assert len(recibidos_ruta1) == 1
    assert recibidos_ruta1[0]["tipo"] == "posicion_bus"
    assert recibidos_ruta1[0]["viaje_id"] == viaje1_id
    assert len(recibidos_empresa) == 1

    # Verificar ventana deslizante en Redis (posiciones:{viaje_id}) para compatibilidad Módulo 04
    muestras = await contexto_flota["redis"].lrange(
        AdaptadorRedisTiempoReal.clave_ventana_posiciones(viaje1_id), 0, -1
    )
    assert len(muestras) >= 2

    # 6. Pasajero busca buses hacia Universidades (3.375, -76.533) desde (3.410, -76.533)
    r_busq = await cliente.get(
        "/pasajero/buses/buscar",
        params={
            "lat_pasajero": 3.410,
            "lon_pasajero": -76.533,
            "lat_destino": 3.375,
            "lon_destino": -76.533,
            "radio_metros": 800,
        },
    )
    assert r_busq.status_code == 200
    fichas = r_busq.json()
    assert len(fichas) == 2
    assert fichas[0]["nombre_empresa"] == "Transportes Cali Express S.A.S."
    assert fichas[0]["eta"]["eta_minutos"] <= fichas[1]["eta"]["eta_minutos"]

    # Verificar paradas condicionales: Ruta 1 sí las expone, Ruta 2 no
    por_ruta = {f["ruta_id"]: f for f in fichas}
    assert len(por_ruta[ruta1_id]["paradas"]) == 2
    assert len(por_ruta[ruta2_id]["paradas"]) == 0

    # 7. Empresa activa desvío temporal en Ruta 1 -> ficha refleja desvío activo
    r_desv = await cliente.put(
        f"/flota/rutas/{ruta1_id}/desvio",
        headers=headers_admin,
        json={
            "activo": True,
            "motivo": "Cierre vial por evento deportivo",
            "geometria": {
                "type": "LineString",
                "coordinates": [[-76.532, 3.451], [-76.540, 3.410], [-76.533, 3.375]],
            },
            "paradas_alternas": [
                {"nombre": "Parada Universidades", "latitud": 3.375, "longitud": -76.533, "orden": 1}
            ],
        },
    )
    assert r_desv.status_code == 200
    r_ficha = await cliente.get(
        f"/pasajero/buses/{viaje1_id}",
        params={"lat_pasajero": 3.410, "lon_pasajero": -76.533},
    )
    assert r_ficha.status_code == 200
    assert r_ficha.json()["tiene_desvio_activo"] is True
    assert r_ficha.json()["motivo_desvio"] == "Cierre vial por evento deportivo"
    assert [p["nombre"] for p in r_ficha.json()["paradas"]] == ["Parada Universidades"]

    # 8. Feeds GTFS estático y GTFS-RT
    r_gtfs_rt = await cliente.get("/pasajero/buses/gtfs-rt")
    assert r_gtfs_rt.status_code == 200
    assert len(r_gtfs_rt.json()["entity"]) == 2

    r_gtfs_est = await cliente.get("/flota/rutas/gtfs-estatico", headers=headers_admin)
    assert r_gtfs_est.status_code == 200
    assert len(r_gtfs_est.json()["routes"]) == 2

    # 9. Conductor 1 finaliza su viaje -> tablero baja a 1 conductor en ruta
    r_fin = await cliente.post(
        "/conductor-bus/viaje/finalizar",
        headers={"Authorization": f"Bearer {tok_c1}"},
    )
    assert r_fin.status_code == 200
    assert r_fin.json()["estado"] == "finalizado"

    r_tab2 = await cliente.get("/flota/tablero", headers=headers_admin)
    assert r_tab2.json()["conductores_en_ruta"] == 1


@pytest.mark.parametrize(
    ("largo_motivo", "largo_referencia", "valida"),
    [(80, 120, True), (81, 120, False), (80, 121, False)],
)
def test_limites_de_motivo_de_desvio_y_referencia_de_parada(
    largo_motivo: int, largo_referencia: int, valida: bool
) -> None:
    datos = {
        "activo": True,
        "motivo": "m" * largo_motivo,
        "paradas_alternas": [
            {
                "nombre": "Parada Parque",
                "latitud": 3.41,
                "longitud": -76.533,
                "orden": 1,
                "referencia": "r" * largo_referencia,
            }
        ],
    }
    if valida:
        ConfigurarDesvioPeticion.model_validate(datos)
        return
    with pytest.raises(ValidationError):
        ConfigurarDesvioPeticion.model_validate(datos)


def test_se_pueden_leer_paradas_antiguas_con_referencia_larga() -> None:
    parada = ParadaBus(
        nombre="Parada Parque", latitud=3.41, longitud=-76.533, orden=1, referencia="r" * 200
    )
    assert mapear_parada(parada).referencia == "r" * 200


def test_websocket_conductor_envia_gps_y_pasajero_recibe_en_vivo(
    configuracion_flota: Configuracion,
) -> None:
    """Prueba end-to-end sobre WebSocket real (`/conductor-bus/viaje/ws` -> Redis -> `/pasajero/buses/ws`)."""
    base_datos = BaseDatosMemoria()
    cliente_redis = fakeredis.aioredis.FakeRedis(decode_responses=True)

    contenedor = ContenedorFlota(
        configuracion=configuracion_flota,
        base_datos_externa=base_datos,
        cliente_redis_externo=cliente_redis,
    )
    app = crear_aplicacion(contenedor=contenedor, configuracion=configuracion_flota)
    empresa_id = "emp-ws-1"
    token_admin = contenedor.gestor_jwt.emitir_par_tokens(
        usuario_id="admin-ws",
        roles_habilitados=[RolUsuario.ADMIN_EMPRESA.value],
        rol_activo=RolUsuario.ADMIN_EMPRESA.value,
        empresa_id=empresa_id,
    ).token_acceso

    with TestClient(app) as client:
        headers_admin = {"Authorization": f"Bearer {token_admin}"}
        c_id = client.post(
            "/flota/conductores",
            headers=headers_admin,
            json={
                "cedula": "555001",
                "nombre": "Conductor WS",
                "horarios_turno": [{"hora_inicio": "00:00", "hora_fin": "23:59"}],
            },
        ).json()["id"]

        ruta_id = client.post(
            "/flota/rutas",
            headers=headers_admin,
            json={
                "nombre": "Ruta WS",
                "origen": "Terminal A",
                "destino": "Estacion B",
                "tarifa_cop": 3000,
                "geometria": {
                    "type": "LineString",
                    "coordinates": [[-76.53, 3.45], [-76.53, 3.40]],
                },
                "duracion_estimada_min": 30,
            },
        ).json()["id"]

        tok_cond = contenedor.gestor_jwt.emitir_par_tokens(
            usuario_id=c_id,
            roles_habilitados=[RolUsuario.CONDUCTOR_BUS.value],
            rol_activo=RolUsuario.CONDUCTOR_BUS.value,
            empresa_id=empresa_id,
        ).token_acceso

        r_ini = client.post(
            "/conductor-bus/viaje/iniciar",
            headers={"Authorization": f"Bearer {tok_cond}"},
            json={"ruta_id": ruta_id, "latitud_inicial": 3.45, "longitud_inicial": -76.53},
        )
        assert r_ini.status_code == 201

        with client.websocket_connect(f"/pasajero/buses/ws?ruta_ids={ruta_id}") as ws_pasajero:
            with client.websocket_connect(f"/conductor-bus/viaje/ws?token={tok_cond}") as ws_conductor:
                ws_conductor.send_json(
                    {
                        "latitud": 3.4321,
                        "longitud": -76.5311,
                        "velocidad_kmh": 28.0,
                        "rumbo_grados": 195.0,
                    }
                )
                ack = ws_conductor.receive_json()
                assert ack["estado"] == "ok"

            evento = ws_pasajero.receive_json()
            assert evento["tipo"] == "posicion_bus"
            assert evento["ruta_id"] == ruta_id
            assert evento["latitud"] == 3.4321
            assert evento["gtfs_rt"]["vehicle"]["position"]["latitude"] == 3.4321
