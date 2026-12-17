"""5.2 Pruebas de integración con persistencia en memoria y Redis simulado de endpoints REST y webhooks en sandbox Wompi."""

import pytest

from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.seguridad_jwt import generar_hash_contrasena
from servicios.autenticacion_core.dominio.entidades import ConductorBusRegistro, Usuario
from servicios.autenticacion_core.pruebas.conftest import (
    construir_payload_webhook_wompi,
)


def _archivos_certificados_prueba() -> dict[str, tuple[str, bytes, str]]:
    return {
        "licencia": ("licencia.pdf", b"%PDF-1.4 licencia", "application/pdf"),
        "soat": ("soat.jpg", b"\xff\xd8\xff soat", "image/jpeg"),
        "tarjeta_propiedad": ("tarjeta.pdf", b"%PDF-1.4 tarjeta", "application/pdf"),
        "antecedentes": ("antecedentes.pdf", b"%PDF-1.4 antecedentes", "application/pdf"),
        "foto": ("foto.png", b"\x89PNG foto", "image/png"),
    }


@pytest.mark.asyncio
async def test_openapi_en_espanol_y_salud(contexto_integracion) -> None:
    cliente = contexto_integracion["cliente"]

    resp_salud = await cliente.get("/salud")
    assert resp_salud.status_code == 200
    assert resp_salud.json()["servicio"] == "autenticacion_core"

    resp_openapi = await cliente.get("/openapi.json")
    assert resp_openapi.status_code == 200
    esquema = resp_openapi.json()
    rutas = esquema["paths"]
    assert "/autenticacion/registro" in rutas
    assert "/autenticacion/conductor-bus" in rutas
    assert "/empresas/registro" in rutas
    assert "/empresas/webhooks/wompi" in rutas
    assert "/superadmin/solicitudes-conductores" in rutas


@pytest.mark.asyncio
async def test_flujo_pasajero_otp_oauth_y_revocacion_sesion_redis(contexto_integracion) -> None:
    cliente = contexto_integracion["cliente"]
    contenedor = contexto_integracion["contenedor"]

    # 1. Solicitar OTP
    correo = "sofia@busveeret.co"
    r_otp = await cliente.post("/autenticacion/otp/solicitar", json={"correo": correo})
    assert r_otp.status_code == 200
    codigo_otp = contenedor.notificador_otp.ultimos_codigos[correo]

    # 2. Registrar usuario con OTP
    r_reg = await cliente.post(
        "/autenticacion/registro",
        json={
            "correo": correo,
            "contrasena": "ClaveSegura2026!",
            "nombre_completo": "Sofía Martínez",
            "codigo_otp": codigo_otp,
        },
    )
    assert r_reg.status_code == 201
    datos_reg = r_reg.json()
    assert datos_reg["usuario"]["rol_activo"] == "pasajero"
    token_acceso = datos_reg["tokens"]["token_acceso"]
    token_refresco = datos_reg["tokens"]["token_refresco"]

    # 3. Consultar perfil con Bearer JWT
    r_perfil = await cliente.get(
        "/autenticacion/mi-perfil",
        headers={"Authorization": f"Bearer {token_acceso}"},
    )
    assert r_perfil.status_code == 200
    assert r_perfil.json()["correo"] == correo

    # 4. Refrescar token
    r_ref = await cliente.post("/autenticacion/refrescar", json={"token_refresco": token_refresco})
    assert r_ref.status_code == 200
    assert "token_acceso" in r_ref.json()

    # 5. Cerrar sesión (revoca JTI en Redis) -> siguiente llamada con mismo token falla con 401
    r_logout = await cliente.post(
        "/autenticacion/cerrar-sesion",
        headers={"Authorization": f"Bearer {token_acceso}"},
    )
    assert r_logout.status_code == 200

    r_revocado = await cliente.get(
        "/autenticacion/mi-perfil",
        headers={"Authorization": f"Bearer {token_acceso}"},
    )
    assert r_revocado.status_code == 401
    assert r_revocado.json()["codigo"] == "TOKEN_REVOCADO"

    # 6. Login OAuth (Google) vincula la misma cuenta existente por correo
    r_oauth = await cliente.post(
        "/autenticacion/oauth",
        json={
            "proveedor": "google",
            "token_id": f"google:sub-google-999:{correo}:Sofía Martínez",
        },
    )
    assert r_oauth.status_code == 200
    assert r_oauth.json()["usuario"]["id"] == datos_reg["usuario"]["id"]


@pytest.mark.asyncio
async def test_flujo_certificados_superadmin_y_alternancia_perfil(contexto_integracion) -> None:
    cliente = contexto_integracion["cliente"]
    contenedor = contexto_integracion["contenedor"]

    # Crear cuenta SuperAdmin directamente en memoria
    superadmin = Usuario(
        correo="superadmin@busveeret.co",
        nombre_completo="SuperAdmin Busveeret",
        hash_contrasena=generar_hash_contrasena("SuperClave2026!"),
        roles_habilitados=[RolUsuario.SUPERADMIN],
        rol_activo=RolUsuario.SUPERADMIN,
    )
    await contenedor.repo_usuarios.crear(superadmin)

    r_login_sa = await cliente.post(
        "/autenticacion/iniciar-sesion",
        json={"correo": "superadmin@busveeret.co", "contrasena": "SuperClave2026!"},
    )
    assert r_login_sa.status_code == 200
    token_sa = r_login_sa.json()["tokens"]["token_acceso"]

    # Registrar Pasajero
    correo = "mateo@busveeret.co"
    await cliente.post("/autenticacion/otp/solicitar", json={"correo": correo})
    otp = contenedor.notificador_otp.ultimos_codigos[correo]
    r_pas = await cliente.post(
        "/autenticacion/registro",
        json={
            "correo": correo,
            "contrasena": "ClaveSegura2026!",
            "nombre_completo": "Mateo Díaz",
            "codigo_otp": otp,
        },
    )
    token_pas = r_pas.json()["tokens"]["token_acceso"]

    # Pasajero sin aprobación intenta alternar a conductor_particular -> 403
    r_alt_bloqueado = await cliente.post(
        "/autenticacion/alternar-perfil",
        json={"rol_destino": "conductor_particular"},
        headers={"Authorization": f"Bearer {token_pas}"},
    )
    assert r_alt_bloqueado.status_code == 403
    assert r_alt_bloqueado.json()["codigo"] == "CONDUCTOR_PARTICULAR_NO_APROBADO"

    # Pasajero no puede consultar panel SuperAdmin -> 403
    r_no_sa = await cliente.get(
        "/superadmin/solicitudes-conductores",
        headers={"Authorization": f"Bearer {token_pas}"},
    )
    assert r_no_sa.status_code == 403

    # Pasajero carga sus 5 certificados -> 201
    r_sol = await cliente.post(
        "/autenticacion/solicitud-conductor-particular",
        files=_archivos_certificados_prueba(),
        headers={"Authorization": f"Bearer {token_pas}"},
    )
    assert r_sol.status_code == 201
    solicitud_id = r_sol.json()["id"]
    assert len(r_sol.json()["documentos"]) == 5

    # SuperAdmin lista y rechaza primero con motivo obligatorio
    r_lista = await cliente.get(
        "/superadmin/solicitudes-conductores?estado=pendiente",
        headers={"Authorization": f"Bearer {token_sa}"},
    )
    assert r_lista.status_code == 200
    assert len(r_lista.json()) == 1

    r_rech = await cliente.post(
        f"/superadmin/solicitudes-conductores/{solicitud_id}/rechazar",
        json={"motivo_rechazo": "Foto del SOAT borrosa"},
        headers={"Authorization": f"Bearer {token_sa}"},
    )
    assert r_rech.status_code == 200
    assert r_rech.json()["solicitud"]["estado"] == "rechazada"
    assert r_rech.json()["usuario"]["estado_conductor_particular"] == "rechazado"

    # Pasajero reenvía certificados y SuperAdmin aprueba
    r_sol2 = await cliente.post(
        "/autenticacion/solicitud-conductor-particular",
        files=_archivos_certificados_prueba(),
        headers={"Authorization": f"Bearer {token_pas}"},
    )
    assert r_sol2.status_code == 201
    solicitud_id_2 = r_sol2.json()["id"]

    r_apr = await cliente.post(
        f"/superadmin/solicitudes-conductores/{solicitud_id_2}/aprobar",
        headers={"Authorization": f"Bearer {token_sa}"},
    )
    assert r_apr.status_code == 200
    assert r_apr.json()["usuario"]["estado_conductor_particular"] == "aprobado"

    # Ahora Pasajero alterna a Conductor Particular exitosamente
    r_alt_ok = await cliente.post(
        "/autenticacion/alternar-perfil",
        json={"rol_destino": "conductor_particular"},
        headers={"Authorization": f"Bearer {token_pas}"},
    )
    assert r_alt_ok.status_code == 200
    assert r_alt_ok.json()["usuario"]["rol_activo"] == "conductor_particular"


@pytest.mark.asyncio
async def test_flujo_empresa_wompi_sandbox_conductor_bus_y_suspension(
    contexto_integracion,
) -> None:
    cliente = contexto_integracion["cliente"]
    contenedor = contexto_integracion["contenedor"]
    cfg = contexto_integracion["configuracion"]

    # Crear SuperAdmin
    superadmin = Usuario(
        correo="sa@busveeret.co",
        nombre_completo="Admin Global",
        hash_contrasena=generar_hash_contrasena("SuperClave2026!"),
        roles_habilitados=[RolUsuario.SUPERADMIN],
        rol_activo=RolUsuario.SUPERADMIN,
    )
    await contenedor.repo_usuarios.crear(superadmin)
    token_sa = (
        await cliente.post(
            "/autenticacion/iniciar-sesion",
            json={"correo": "sa@busveeret.co", "contrasena": "SuperClave2026!"},
        )
    ).json()["tokens"]["token_acceso"]

    # 1. Registro de empresa -> pendiente_pago + codigo_empresa único
    r_emp = await cliente.post(
        "/empresas/registro",
        json={
            "razon_social": "Buses Metropolitanos S.A.S.",
            "nit": "901222333-4",
            "correo_corporativo": "gerencia@busesmetro.co",
            "contrasena": "ClaveEmpresa2026!",
            "telefono": "+573101112233",
            "direccion": "Av. Roosevelt # 25-10",
        },
    )
    assert r_emp.status_code == 201
    empresa = r_emp.json()["empresa"]
    empresa_id = empresa["id"]
    codigo_empresa = empresa["codigo_empresa"]
    assert empresa["estado_suscripcion"] == "pendiente_pago"

    # Registro duplicado mismo NIT -> 409
    r_emp_dup = await cliente.post(
        "/empresas/registro",
        json={
            "razon_social": "Otra Razón",
            "nit": "901222333-4",
            "correo_corporativo": "otro@busesmetro.co",
            "contrasena": "ClaveEmpresa2026!",
            "telefono": "+573109998877",
            "direccion": "Calle 2",
        },
    )
    assert r_emp_dup.status_code == 409

    # 2. Login corporativo requiere OTP válido
    r_login_sin_otp = await cliente.post(
        "/autenticacion/iniciar-sesion",
        json={"correo": "gerencia@busesmetro.co", "contrasena": "ClaveEmpresa2026!"},
    )
    assert r_login_sin_otp.status_code == 401
    assert r_login_sin_otp.json()["codigo"] == "OTP_REQUERIDO_EMPRESA"

    await cliente.post("/autenticacion/otp/solicitar", json={"correo": "gerencia@busesmetro.co"})
    otp_emp = contenedor.notificador_otp.ultimos_codigos["gerencia@busesmetro.co"]
    r_login_emp = await cliente.post(
        "/autenticacion/iniciar-sesion",
        json={
            "correo": "gerencia@busesmetro.co",
            "contrasena": "ClaveEmpresa2026!",
            "codigo_otp": otp_emp,
        },
    )
    assert r_login_emp.status_code == 200
    token_emp = r_login_emp.json()["tokens"]["token_acceso"]

    # Registrar conductor de bus en la colección `conductores_bus`
    await contenedor.repo_conductores_bus.crear(
        ConductorBusRegistro(empresa_id=empresa_id, cedula="1144001122", nombre="Luis Torres")
    )

    # 3. Conductor de bus NO puede ingresar antes de pagar suscripción Wompi
    r_cond_antes = await cliente.post(
        "/autenticacion/conductor-bus",
        json={"cedula": "1144001122", "codigo_empresa": codigo_empresa},
    )
    assert r_cond_antes.status_code == 403

    # 4. Iniciar checkout Wompi sandbox
    r_chk = await cliente.post(
        "/empresas/suscripcion/checkout",
        json={"monto_cop": 150000},
        headers={"Authorization": f"Bearer {token_emp}"},
    )
    assert r_chk.status_code == 201
    referencia = r_chk.json()["referencia_pago"]
    assert r_chk.json()["moneda"] == "COP"
    assert r_chk.json()["monto_centavos"] == 15000000

    # 5. Webhook con firma inválida -> 401
    payload_invalido, checksum_invalido = construir_payload_webhook_wompi(
        referencia_pago=referencia,
        estado="APPROVED",
        secreto_eventos=cfg.wompi_secreto_eventos,
        alterar_firma=True,
    )
    r_wh_malo = await cliente.post(
        "/empresas/webhooks/wompi",
        json=payload_invalido,
        headers={"X-Event-Checksum": checksum_invalido},
    )
    assert r_wh_malo.status_code == 401

    # 6. Webhook APPROVED firmado -> activa empresa
    payload_ok, checksum_ok = construir_payload_webhook_wompi(
        referencia_pago=referencia,
        estado="APPROVED",
        secreto_eventos=cfg.wompi_secreto_eventos,
    )
    r_wh_ok = await cliente.post(
        "/empresas/webhooks/wompi",
        json=payload_ok,
        headers={"X-Event-Checksum": checksum_ok},
    )
    assert r_wh_ok.status_code == 200
    assert r_wh_ok.json()["estado_empresa"] == "activa"
    assert r_wh_ok.json()["idempotente"] is False

    # Reenvío idempotente
    r_wh_dup = await cliente.post(
        "/empresas/webhooks/wompi",
        json=payload_ok,
        headers={"X-Event-Checksum": checksum_ok},
    )
    assert r_wh_dup.status_code == 200
    assert r_wh_dup.json()["idempotente"] is True

    # 7. Conductor de bus ahora inicia sesión solo con cédula + código_empresa
    r_cond_ok = await cliente.post(
        "/autenticacion/conductor-bus",
        json={"cedula": "1144001122", "codigo_empresa": codigo_empresa},
    )
    assert r_cond_ok.status_code == 200
    assert r_cond_ok.json()["rol_activo"] == "conductor_bus"
    assert r_cond_ok.json()["empresa_id"] == empresa_id

    # 8. SuperAdmin suspende la empresa -> bloquea dashboard de empresa y acceso de conductores
    r_susp = await cliente.post(
        f"/superadmin/empresas/{empresa_id}/suspender",
        json={"motivo": "Suspensión preventiva por auditoría"},
        headers={"Authorization": f"Bearer {token_sa}"},
    )
    assert r_susp.status_code == 200
    assert r_susp.json()["estado_suscripcion"] == "suspendida"

    r_mi_emp_bloq = await cliente.get(
        "/empresas/mi-empresa",
        headers={"Authorization": f"Bearer {token_emp}"},
    )
    assert r_mi_emp_bloq.status_code == 403

    r_cond_bloq = await cliente.post(
        "/autenticacion/conductor-bus",
        json={"cedula": "1144001122", "codigo_empresa": codigo_empresa},
    )
    assert r_cond_bloq.status_code == 403

    # 9. SuperAdmin reactiva la empresa -> vuelve a estado activa
    r_react = await cliente.post(
        f"/superadmin/empresas/{empresa_id}/reactivar",
        headers={"Authorization": f"Bearer {token_sa}"},
    )
    assert r_react.status_code == 200
    assert r_react.json()["estado_suscripcion"] == "activa"

    r_mi_emp_ok = await cliente.get(
        "/empresas/mi-empresa",
        headers={"Authorization": f"Bearer {token_emp}"},
    )
    assert r_mi_emp_ok.status_code == 200
    assert len(r_mi_emp_ok.json()["suscripciones"]) == 1
