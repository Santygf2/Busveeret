"""Pruebas de integración del Módulo 03: concurrencia sin overbooking, mascotas y flujos completos."""

import asyncio
from datetime import datetime, timedelta, timezone

import fakeredis.aioredis
import httpx
import pytest
from mongomock_motor import AsyncMongoMockClient

from compartido.configuracion import Configuracion
from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.almacenamiento_local import AdaptadorAlmacenamientoLocal
from servicios.viajes_particulares.infraestructura.dependencias import ContenedorParticular
from servicios.viajes_particulares.infraestructura.repositorios_mongo import (
    asegurar_indices_particular,
)
from servicios.viajes_particulares.main import crear_aplicacion_particular


@pytest.fixture
async def entorno_particular(tmp_path):
    """Configura aplicación FastAPI aislada con MongoMock, FakeRedis y almacenamiento temporal."""
    config = Configuracion(
        jwt_secreto="secreto_pruebas_modulo_03_busveeret_2026_seguro",
        almacenamiento_directorio_local=str(tmp_path),
    )
    cliente_mongo = AsyncMongoMockClient()
    bd = cliente_mongo["busveeret_particular_test"]
    await asegurar_indices_particular(bd)

    redis_fake = fakeredis.aioredis.FakeRedis(decode_responses=True)
    almacenamiento = AdaptadorAlmacenamientoLocal(
        directorio_base=str(tmp_path), url_base="http://localhost:8003/archivos"
    )
    contenedor = ContenedorParticular(
        configuracion=config,
        base_datos_externa=bd,
        cliente_redis_externo=redis_fake,
        almacenamiento_externo=almacenamiento,
    )
    app = crear_aplicacion_particular(contenedor=contenedor)

    def emitir_token(usuario_id: str, rol: RolUsuario) -> dict[str, str]:
        par = contenedor.gestor_jwt.emitir_par_tokens(
            usuario_id=usuario_id,
            roles_habilitados=[rol.value],
            rol_activo=rol.value,
        )
        return {"Authorization": f"Bearer {par.token_acceso}"}

    async with httpx.AsyncClient(
        transport=httpx.ASGITransport(app=app),
        base_url="http://testserver",
    ) as cliente:
        yield {
            "cliente": cliente,
            "bd": bd,
            "redis": redis_fake,
            "contenedor": contenedor,
            "headers": emitir_token,
        }

    await redis_fake.aclose()


@pytest.mark.asyncio
async def test_concurrencia_ultimo_cupo_cero_overbooking(entorno_particular) -> None:
    """Simula 5 aceptaciones simultáneas sobre el último cupo disponible: exactamente 1 gana."""
    cliente: httpx.AsyncClient = entorno_particular["cliente"]
    bd = entorno_particular["bd"]
    headers = entorno_particular["headers"]

    conductor_id = "cond-part-1"
    await bd["usuarios"].insert_one(
        {"_id": conductor_id, "estado_conductor_particular": "aprobado"}
    )
    h_cond = headers(conductor_id, RolUsuario.CONDUCTOR_PARTICULAR)

    # 1. Registrar vehículo con capacidad 3 y publicar ruta en curso
    resp_veh = await cliente.post(
        "/particulares/vehiculos",
        json={
            "placa": "ABC123",
            "tipo_vehiculo": "carro",
            "capacidad_total": 3,
            "foto_url": "https://cdn.busveeret.co/v/abc123.jpg",
            "nombre_conductor": "Carlos Particular",
        },
        headers=h_cond,
    )
    assert resp_veh.status_code == 201
    vehiculo_id = resp_veh.json()["id"]

    resp_ruta = await cliente.post(
        "/particulares/rutas",
        json={
            "vehiculo_id": vehiculo_id,
            "tipo": "en_curso",
            "origen_nombre": "Envigado",
            "destino_nombre": "Centro Medellín",
            "coordenadas": [
                {"latitud": 6.1719, "longitud": -75.5863},
                {"latitud": 6.2442, "longitud": -75.5812},
            ],
            "precio_individual_cop": 5000,
            "capacidad_ofrecida": 3,
            "politica_mascotas": {"acepta_mascotas": False},
        },
        headers=h_cond,
    )
    assert resp_ruta.status_code == 201
    ruta_id = resp_ruta.json()["id"]
    assert resp_ruta.json()["cupos_disponibles"] == 3

    # 2. Aceptar primero una solicitud de 2 pasajeros -> queda exactamente 1 cupo disponible
    h_pas0 = headers("pas-inicial", RolUsuario.PASAJERO)
    r0 = await cliente.post(
        "/particulares/reservas",
        json={"ruta_id": ruta_id, "cantidad_personas": 2, "lleva_mascota": False},
        headers=h_pas0,
    )
    assert r0.status_code == 201
    acep0 = await cliente.post(
        f"/particulares/reservas/{r0.json()['id']}/aceptar",
        headers=h_cond,
    )
    assert acep0.status_code == 200
    assert acep0.json()["cupos_disponibles_ruta"] == 1

    # 3. Cinco pasajeros distintos solicitan el último cupo disponible
    ids_reservas: list[str] = []
    for idx in range(5):
        h_pas = headers(f"pas-conc-{idx}", RolUsuario.PASAJERO)
        r = await cliente.post(
            "/particulares/reservas",
            json={"ruta_id": ruta_id, "cantidad_personas": 1, "lleva_mascota": False},
            headers=h_pas,
        )
        assert r.status_code == 201
        ids_reservas.append(r.json()["id"])

    # 4. El conductor intenta aceptar las 5 solicitudes en paralelo sobre el último cupo
    respuestas = await asyncio.gather(
        *[
            cliente.post(f"/particulares/reservas/{rid}/aceptar", headers=h_cond)
            for rid in ids_reservas
        ]
    )

    exitosas = [resp for resp in respuestas if resp.status_code == 200]
    conflictos = [resp for resp in respuestas if resp.status_code == 409]

    assert len(exitosas) == 1
    assert len(conflictos) == 4
    assert exitosas[0].json()["cupos_disponibles_ruta"] == 0
    for conf in conflictos:
        assert conf.json()["codigo"] == "CUPOS_INSUFICIENTES"

    # 5. Verificar integridad en MongoDB: cupos_disponibles == 0 (cero overbooking)
    ruta_doc = await bd["rutas_particulares"].find_one({"_id": ruta_id})
    assert ruta_doc["cupos_disponibles"] == 0

    # 6. Verificar doble aceptación concurrente de la misma reserva tampoco duplica descuento
    # Liberamos primero los 2 cupos de r0 mediante descenso
    desc = await cliente.post(
        f"/particulares/reservas/{r0.json()['id']}/descenso",
        headers=h_cond,
    )
    assert desc.status_code == 200
    assert desc.json()["cupos_disponibles_ruta"] == 2

    # Tomamos una reserva que quedó pendiente y disparamos 2 aceptar simultáneos sobre el mismo ID
    pendientes = [
        rid
        for rid, resp in zip(ids_reservas, respuestas)
        if resp.status_code == 409
    ]
    doble = await asyncio.gather(
        cliente.post(f"/particulares/reservas/{pendientes[0]}/aceptar", headers=h_cond),
        cliente.post(f"/particulares/reservas/{pendientes[0]}/aceptar", headers=h_cond),
    )
    assert sorted(r.status_code for r in doble) == [200, 409]
    ruta_doc_post = await bd["rutas_particulares"].find_one({"_id": ruta_id})
    assert ruta_doc_post["cupos_disponibles"] == 1


@pytest.mark.asyncio
async def test_filtrado_politica_mascotas_y_flujo_completo_en_curso_y_programado(
    entorno_particular,
) -> None:
    """Verifica bloqueo sin aprobación/mascota, filtrado por política y flujos en_curso + programada."""
    cliente: httpx.AsyncClient = entorno_particular["cliente"]
    bd = entorno_particular["bd"]
    headers = entorno_particular["headers"]

    # Verificar índices 2dsphere en rutas_particulares
    indices = await bd["rutas_particulares"].index_information()
    assert "idx_rutas_particulares_geometria_2dsphere" in indices
    assert "idx_rutas_particulares_ubicacion_2dsphere" in indices

    # 1. Conductor NO aprobado no puede registrar vehículo
    await bd["usuarios"].insert_one(
        {"_id": "cond-pendiente", "estado_conductor_particular": "pendiente"}
    )
    resp_bloqueado = await cliente.post(
        "/particulares/vehiculos",
        json={
            "placa": "ZZZ999",
            "tipo_vehiculo": "carro",
            "capacidad_total": 4,
            "foto_url": "https://cdn.busveeret.co/v/zzz999.jpg",
            "nombre_conductor": "No Aprobado",
        },
        headers=headers("cond-pendiente", RolUsuario.CONDUCTOR_PARTICULAR),
    )
    assert resp_bloqueado.status_code == 403
    assert resp_bloqueado.json()["codigo"] == "CONDUCTOR_NO_APROBADO"

    # 2. Dos conductores aprobados publican rutas:
    #    - Conductor A: ruta EN_CURSO solo perros pequeños
    #    - Conductor B: ruta PROGRAMADA futura perros y gatos hasta grandes
    await bd["usuarios"].insert_many(
        [
            {"_id": "cond-a", "estado_conductor_particular": "aprobado"},
            {"_id": "cond-b", "estado_conductor_particular": "aprobado"},
        ]
    )
    h_a = headers("cond-a", RolUsuario.CONDUCTOR_PARTICULAR)
    h_b = headers("cond-b", RolUsuario.CONDUCTOR_PARTICULAR)

    veh_a = (
        await cliente.post(
            "/particulares/vehiculos",
            json={
                "placa": "PET001",
                "tipo_vehiculo": "carro",
                "capacidad_total": 4,
                "foto_url": "https://cdn.busveeret.co/v/pet001.jpg",
                "nombre_conductor": "Ana Conductora",
                "foto_conductor_url": "https://cdn.busveeret.co/u/ana.jpg",
            },
            headers=h_a,
        )
    ).json()["id"]

    veh_b = (
        await cliente.post(
            "/particulares/vehiculos",
            json={
                "placa": "PET002",
                "tipo_vehiculo": "buseta",
                "capacidad_total": 10,
                "foto_url": "https://cdn.busveeret.co/v/pet002.jpg",
                "nombre_conductor": "Bruno Conductor",
            },
            headers=h_b,
        )
    ).json()["id"]

    ruta_a = (
        await cliente.post(
            "/particulares/rutas",
            json={
                "vehiculo_id": veh_a,
                "tipo": "en_curso",
                "origen_nombre": "Sabaneta",
                "destino_nombre": "Poblado",
                "coordenadas": [
                    {"latitud": 6.1515, "longitud": -75.6164},
                    {"latitud": 6.2088, "longitud": -75.5670},
                ],
                "precio_individual_cop": 7000,
                "capacidad_ofrecida": 3,
                "politica_mascotas": {
                    "acepta_mascotas": True,
                    "especies_permitidas": ["perro"],
                    "tamano_maximo": "pequeno",
                },
            },
            headers=h_a,
        )
    ).json()
    assert ruta_a["estado"] == "en_curso"
    assert ruta_a["ubicacion_actual"] is not None

    hora_futura = (datetime.now(timezone.utc) + timedelta(hours=3)).isoformat()
    ruta_b = (
        await cliente.post(
            "/particulares/rutas",
            json={
                "vehiculo_id": veh_b,
                "tipo": "programada",
                "origen_nombre": "Sabaneta",
                "destino_nombre": "Poblado",
                "coordenadas": [
                    {"latitud": 6.1515, "longitud": -75.6164},
                    {"latitud": 6.2088, "longitud": -75.5670},
                ],
                "precio_individual_cop": 8500,
                "capacidad_ofrecida": 6,
                "hora_salida": hora_futura,
                "politica_mascotas": {
                    "acepta_mascotas": True,
                    "especies_permitidas": ["perro", "gato"],
                    "tamano_maximo": "grande",
                },
            },
            headers=h_b,
        )
    ).json()
    assert ruta_b["estado"] == "programada"

    # 3. Pasajero intenta buscar con mascota SIN tener mascota registrada -> bloqueado
    h_pas = headers("pas-mascotas", RolUsuario.PASAJERO)
    busq_sin_mascota = await cliente.get(
        "/particulares/rutas/buscar",
        params={
            "destino_lat": 6.2088,
            "destino_lon": -75.5670,
            "cantidad_personas": 1,
            "lleva_mascota": "true",
        },
        headers=h_pas,
    )
    assert busq_sin_mascota.status_code == 400
    assert busq_sin_mascota.json()["codigo"] == "MASCOTA_NO_REGISTRADA"

    # 4. Pasajero registra un perro pequeño y un perro grande con foto de carnet de vacunas
    perro_peq = (
        await cliente.post(
            "/mascotas",
            data={
                "nombre": "Coco",
                "especie": "perro",
                "raza": "Poodle",
                "tamano": "pequeno",
                "peso_kg": "5.2",
            },
            files={"carnet_vacunas": ("carnet_coco.jpg", b"\xff\xd8\xff\xe0coco", "image/jpeg")},
            headers=h_pas,
        )
    )
    assert perro_peq.status_code == 201
    perro_peq_id = perro_peq.json()["id"]

    perro_grande = (
        await cliente.post(
            "/mascotas",
            data={
                "nombre": "Max",
                "especie": "perro",
                "raza": "Labrador",
                "tamano": "grande",
                "peso_kg": "32.0",
            },
            files={"carnet_vacunas": ("carnet_max.png", b"\x89PNG\r\nmax", "image/png")},
            headers=h_pas,
        )
    )
    assert perro_grande.status_code == 201
    perro_grande_id = perro_grande.json()["id"]

    # 5. Búsqueda con perro pequeño -> aparecen AMBAS rutas (A en_curso con ETA y B programada)
    busq_peq = await cliente.get(
        "/particulares/rutas/buscar",
        params={
            "destino_lat": 6.2088,
            "destino_lon": -75.5670,
            "cantidad_personas": 1,
            "lleva_mascota": "true",
            "mascota_id": perro_peq_id,
        },
        headers=h_pas,
    )
    assert busq_peq.status_code == 200
    ids_peq = {item["ruta"]["id"] for item in busq_peq.json()}
    assert ids_peq == {ruta_a["id"], ruta_b["id"]}
    ficha_a = next(i for i in busq_peq.json() if i["ruta"]["id"] == ruta_a["id"])
    assert ficha_a["ruta"]["placa_vehiculo"] == "PET001"
    assert ficha_a["ruta"]["nombre_conductor"] == "Ana Conductora"
    assert ficha_a["eta_minutos"] is not None

    # 6. Búsqueda con perro grande -> solo aparece ruta B (excluye ruta A solo perros pequeños)
    busq_grande = await cliente.get(
        "/particulares/rutas/buscar",
        params={
            "destino_lat": 6.2088,
            "destino_lon": -75.5670,
            "cantidad_personas": 1,
            "lleva_mascota": "true",
            "mascota_id": perro_grande_id,
        },
        headers=h_pas,
    )
    assert busq_grande.status_code == 200
    assert [item["ruta"]["id"] for item in busq_grande.json()] == [ruta_b["id"]]

    # 7. Intentar reservar ruta A con perro grande -> bloqueado por política de mascotas
    res_incomp = await cliente.post(
        "/particulares/reservas",
        json={
            "ruta_id": ruta_a["id"],
            "cantidad_personas": 1,
            "lleva_mascota": True,
            "mascota_id": perro_grande_id,
        },
        headers=h_pas,
    )
    assert res_incomp.status_code == 400
    assert res_incomp.json()["codigo"] == "POLITICA_MASCOTAS_NO_COMPATIBLE"

    # 8. Flujo completo EN_CURSO: solicitar con perro pequeño -> aceptar -> actualizar GPS -> cancelar (libera cupo)
    res_a = (
        await cliente.post(
            "/particulares/reservas",
            json={
                "ruta_id": ruta_a["id"],
                "cantidad_personas": 2,
                "lleva_mascota": True,
                "mascota_id": perro_peq_id,
            },
            headers=h_pas,
        )
    )
    assert res_a.status_code == 201
    res_a_id = res_a.json()["id"]

    acep_a = await cliente.post(f"/particulares/reservas/{res_a_id}/aceptar", headers=h_a)
    assert acep_a.status_code == 200
    assert acep_a.json()["cupos_disponibles_ruta"] == 1

    gps_a = await cliente.post(
        f"/particulares/rutas/{ruta_a['id']}/ubicacion",
        json={"latitud": 6.1800, "longitud": -75.5900},
        headers=h_a,
    )
    assert gps_a.status_code == 200
    assert gps_a.json()["ubicacion_actual"]["coordinates"] == [-75.5900, 6.1800]

    canc_a = await cliente.post(f"/particulares/reservas/{res_a_id}/cancelar", headers=h_pas)
    assert canc_a.status_code == 200
    assert canc_a.json()["reserva"]["estado"] == "cancelada"
    assert canc_a.json()["cupos_disponibles_ruta"] == 3

    # 9. Flujo completo PROGRAMADA: reservar -> aceptar -> iniciar ruta programada -> finalizar (cierra reserva)
    res_b = (
        await cliente.post(
            "/particulares/reservas",
            json={
                "ruta_id": ruta_b["id"],
                "cantidad_personas": 2,
                "lleva_mascota": True,
                "mascota_id": perro_grande_id,
            },
            headers=h_pas,
        )
    )
    assert res_b.status_code == 201
    acep_b = await cliente.post(
        f"/particulares/reservas/{res_b.json()['id']}/aceptar",
        headers=h_b,
    )
    assert acep_b.status_code == 200
    assert acep_b.json()["cupos_disponibles_ruta"] == 4

    iniciar_b = await cliente.post(f"/particulares/rutas/{ruta_b['id']}/iniciar", headers=h_b)
    assert iniciar_b.status_code == 200
    assert iniciar_b.json()["estado"] == "en_curso"

    fin_b = await cliente.post(f"/particulares/rutas/{ruta_b['id']}/finalizar", headers=h_b)
    assert fin_b.status_code == 200
    assert fin_b.json()["ruta"]["estado"] == "finalizada"
    assert fin_b.json()["reservas_cerradas"] == 1


@pytest.mark.asyncio
async def test_openapi_en_espanol_y_salud_particular(entorno_particular) -> None:
    """Verifica que Swagger/OpenAPI y /salud del Módulo 03 estén disponibles en español."""
    cliente: httpx.AsyncClient = entorno_particular["cliente"]

    salud = await cliente.get("/salud")
    assert salud.status_code == 200
    assert salud.json() == {"servicio": "viajes_particulares", "estado": "activo"}

    openapi = await cliente.get("/openapi.json")
    assert openapi.status_code == 200
    esquema = openapi.json()
    assert "Viajes Particulares" in esquema["info"]["title"]
    assert "/mascotas" in esquema["paths"]
    assert "/particulares/rutas" in esquema["paths"]
    assert "/particulares/rutas/buscar" in esquema["paths"]
    assert "/particulares/reservas" in esquema["paths"]

