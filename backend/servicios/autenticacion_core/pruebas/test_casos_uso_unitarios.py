"""5.1 Pruebas unitarias de casos de uso del Módulo 01 (sin dependencias externas)."""

from datetime import UTC, datetime, timedelta

import pytest

from compartido.configuracion import Configuracion
from compartido.dominio.excepciones import (
    ErrorAutenticacion,
    ErrorAutorizacion,
    ErrorConflicto,
    ErrorValidacion,
)
from compartido.dominio.roles import (
    EstadoConductorParticular,
    EstadoSolicitudAprobacion,
    EstadoSuscripcionEmpresa,
    RolUsuario,
)
from compartido.infraestructura.seguridad_jwt import GestorJWT
from servicios.autenticacion_core.aplicacion.casos_uso_auth import (
    AlternarPerfilUsuario,
    AutenticarConductorBus,
)
from servicios.autenticacion_core.aplicacion.casos_uso_empresas import (
    IniciarCheckoutWompi,
    ProcesarWebhookWompi,
    RegistrarEmpresa,
)
from servicios.autenticacion_core.aplicacion.casos_uso_superadmin import (
    AprobarConductorParticular,
    ReactivarEmpresa,
    RechazarConductorParticular,
    SuspenderEmpresa,
)
from servicios.autenticacion_core.dominio.entidades import (
    ConductorBusRegistro,
    DocumentoCertificado,
    Empresa,
    SolicitudAprobacion,
    SuscripcionWompi,
    Usuario,
)
from servicios.autenticacion_core.dominio.puertos import (
    PuertoRepositorioConductoresBus,
    PuertoRepositorioEmpresas,
    PuertoRepositorioSolicitudesAprobacion,
    PuertoRepositorioSuscripcionesWompi,
    PuertoRepositorioUsuarios,
)
from servicios.autenticacion_core.infraestructura.adaptador_wompi import (
    AdaptadorPasarelaWompi,
)
from servicios.autenticacion_core.pruebas.conftest import (
    construir_payload_webhook_wompi,
)


# === Repositorios en memoria para pruebas unitarias puras ===


class RepoUsuariosMemoria(PuertoRepositorioUsuarios):
    def __init__(self) -> None:
        self.datos: dict[str, Usuario] = {}

    async def crear(self, usuario: Usuario) -> Usuario:
        self.datos[usuario.id] = usuario
        return usuario

    async def actualizar(self, usuario: Usuario) -> Usuario:
        self.datos[usuario.id] = usuario
        return usuario

    async def buscar_por_id(self, usuario_id: str) -> Usuario | None:
        return self.datos.get(usuario_id)

    async def buscar_por_correo(self, correo: str) -> Usuario | None:
        objetivo = correo.strip().lower()
        return next((u for u in self.datos.values() if u.correo == objetivo), None)

    async def buscar_por_oauth(self, proveedor: str, proveedor_usuario_id: str) -> Usuario | None:
        return next(
            (u for u in self.datos.values() if u.oauth_proveedores.get(proveedor) == proveedor_usuario_id),
            None,
        )


class RepoEmpresasMemoria(PuertoRepositorioEmpresas):
    def __init__(self) -> None:
        self.datos: dict[str, Empresa] = {}

    async def crear(self, empresa: Empresa) -> Empresa:
        self.datos[empresa.id] = empresa
        return empresa

    async def actualizar(self, empresa: Empresa) -> Empresa:
        self.datos[empresa.id] = empresa
        return empresa

    async def buscar_por_id(self, empresa_id: str) -> Empresa | None:
        return self.datos.get(empresa_id)

    async def buscar_por_nit(self, nit: str) -> Empresa | None:
        return next((e for e in self.datos.values() if e.nit == nit.strip()), None)

    async def buscar_por_codigo(self, codigo_empresa: str) -> Empresa | None:
        codigo = codigo_empresa.strip().upper()
        return next((e for e in self.datos.values() if e.codigo_empresa == codigo), None)

    async def listar_todas(self, estado: str | None = None) -> list[Empresa]:
        if not estado:
            return list(self.datos.values())
        return [e for e in self.datos.values() if e.estado_suscripcion.value == estado]


class RepoSuscripcionesMemoria(PuertoRepositorioSuscripcionesWompi):
    def __init__(self) -> None:
        self.datos: dict[str, SuscripcionWompi] = {}

    async def crear(self, suscripcion: SuscripcionWompi) -> SuscripcionWompi:
        self.datos[suscripcion.id] = suscripcion
        return suscripcion

    async def actualizar(self, suscripcion: SuscripcionWompi) -> SuscripcionWompi:
        self.datos[suscripcion.id] = suscripcion
        return suscripcion

    async def buscar_por_referencia(self, referencia_pago: str) -> SuscripcionWompi | None:
        return next((s for s in self.datos.values() if s.referencia_pago == referencia_pago), None)

    async def listar_por_empresa(self, empresa_id: str) -> list[SuscripcionWompi]:
        return [s for s in self.datos.values() if s.empresa_id == empresa_id]


class RepoSolicitudesMemoria(PuertoRepositorioSolicitudesAprobacion):
    def __init__(self) -> None:
        self.datos: dict[str, SolicitudAprobacion] = {}

    async def crear(self, solicitud: SolicitudAprobacion) -> SolicitudAprobacion:
        self.datos[solicitud.id] = solicitud
        return solicitud

    async def actualizar(self, solicitud: SolicitudAprobacion) -> SolicitudAprobacion:
        self.datos[solicitud.id] = solicitud
        return solicitud

    async def buscar_por_id(self, solicitud_id: str) -> SolicitudAprobacion | None:
        return self.datos.get(solicitud_id)

    async def buscar_ultima_por_usuario(self, usuario_id: str) -> SolicitudAprobacion | None:
        de_usuario = [s for s in self.datos.values() if s.usuario_id == usuario_id]
        return de_usuario[-1] if de_usuario else None

    async def listar(self, estado: str | None = None) -> list[SolicitudAprobacion]:
        if not estado:
            return list(self.datos.values())
        return [s for s in self.datos.values() if s.estado.value == estado]


class RepoConductoresBusMemoria(PuertoRepositorioConductoresBus):
    def __init__(self) -> None:
        self.datos: list[ConductorBusRegistro] = []

    async def crear(self, conductor: ConductorBusRegistro) -> ConductorBusRegistro:
        self.datos.append(conductor)
        return conductor

    async def buscar_por_empresa_y_cedula(
        self,
        empresa_id: str,
        cedula: str,
    ) -> ConductorBusRegistro | None:
        return next(
            (c for c in self.datos if c.empresa_id == empresa_id and c.cedula == cedula.strip()),
            None,
        )


# === Pruebas unitarias ===


@pytest.mark.asyncio
async def test_alternancia_perfil_bloqueada_sin_aprobacion_y_permitida_tras_aprobacion(
    configuracion_pruebas: Configuracion,
) -> None:
    repo_usuarios = RepoUsuariosMemoria()
    repo_solicitudes = RepoSolicitudesMemoria()
    gestor_jwt = GestorJWT(configuracion_pruebas)

    usuario = Usuario(correo="julian@busveeret.co", nombre_completo="Julián Rojas")
    await repo_usuarios.crear(usuario)

    alternar = AlternarPerfilUsuario(repo_usuarios=repo_usuarios, gestor_jwt=gestor_jwt)

    # Sin aprobación debe rechazar el cambio a conductor_particular
    with pytest.raises(ErrorAutorizacion) as exc_info:
        await alternar.ejecutar(usuario.id, RolUsuario.CONDUCTOR_PARTICULAR)
    assert exc_info.value.codigo == "CONDUCTOR_PARTICULAR_NO_APROBADO"

    # SuperAdmin aprueba solicitud
    solicitud = SolicitudAprobacion(
        usuario_id=usuario.id,
        documentos=[
            DocumentoCertificado("licencia", "http://x/l.pdf", "k", "h", "l.pdf"),
        ],
    )
    await repo_solicitudes.crear(solicitud)

    aprobar = AprobarConductorParticular(repo_solicitudes=repo_solicitudes, repo_usuarios=repo_usuarios)
    solicitud_act, usuario_act = await aprobar.ejecutar(solicitud.id, superadmin_id="super-1")
    assert solicitud_act.estado == EstadoSolicitudAprobacion.APROBADA
    assert usuario_act.estado_conductor_particular == EstadoConductorParticular.APROBADO

    # Ahora alternar a conductor_particular funciona y emite nuevo JWT con rol_activo actualizado
    resultado = await alternar.ejecutar(usuario.id, RolUsuario.CONDUCTOR_PARTICULAR)
    assert resultado.usuario.rol_activo == RolUsuario.CONDUCTOR_PARTICULAR
    claims = gestor_jwt.decodificar_token(resultado.tokens.token_acceso)
    assert claims.rol_activo == RolUsuario.CONDUCTOR_PARTICULAR.value

    # También permite regresar a pasajero sin cerrar sesión
    resultado_vuelta = await alternar.ejecutar(usuario.id, RolUsuario.PASAJERO)
    assert resultado_vuelta.usuario.rol_activo == RolUsuario.PASAJERO


@pytest.mark.asyncio
async def test_registro_empresa_genera_codigo_unico_y_rechaza_nit_duplicado(
    configuracion_pruebas: Configuracion,
) -> None:
    repo_empresas = RepoEmpresasMemoria()
    repo_usuarios = RepoUsuariosMemoria()
    gestor_jwt = GestorJWT(configuracion_pruebas)

    registrar = RegistrarEmpresa(
        repo_empresas=repo_empresas,
        repo_usuarios=repo_usuarios,
        gestor_jwt=gestor_jwt,
    )

    resultado = await registrar.ejecutar(
        razon_social="Expreso Palmira S.A.",
        nit="890123456-1",
        correo_corporativo="admin@expresopalmira.co",
        contrasena="ClaveEmpresa2026!",
        telefono="+573001234567",
        direccion="Av. 3N # 40-12",
    )

    assert resultado.empresa.estado_suscripcion == EstadoSuscripcionEmpresa.PENDIENTE_PAGO
    assert resultado.empresa.codigo_empresa.startswith("BUS-")
    assert len(resultado.empresa.codigo_empresa) == 10
    assert resultado.usuario_admin.rol_activo == RolUsuario.ADMIN_EMPRESA
    assert resultado.usuario_admin.empresa_id == resultado.empresa.id

    with pytest.raises(ErrorConflicto) as exc_info:
        await registrar.ejecutar(
            razon_social="Otra Empresa",
            nit="890123456-1",
            correo_corporativo="otro@otra.co",
            contrasena="ClaveEmpresa2026!",
            telefono="+573009999999",
            direccion="Calle 5 # 1-1",
        )
    assert exc_info.value.codigo == "NIT_DUPLICADO"


@pytest.mark.asyncio
async def test_login_conductor_bus_valida_codigo_y_suscripcion_activa(
    configuracion_pruebas: Configuracion,
) -> None:
    repo_empresas = RepoEmpresasMemoria()
    repo_conductores = RepoConductoresBusMemoria()
    gestor_jwt = GestorJWT(configuracion_pruebas)

    empresa = Empresa(
        razon_social="Buses del Sur",
        nit="900555666-2",
        codigo_empresa="BUS-SUR123",
        correo="contacto@busessur.co",
        telefono="3000000000",
        direccion="Calle 1",
        estado_suscripcion=EstadoSuscripcionEmpresa.PENDIENTE_PAGO,
    )
    await repo_empresas.crear(empresa)
    await repo_conductores.crear(
        ConductorBusRegistro(empresa_id=empresa.id, cedula="10203040", nombre="Carlos Ruiz")
    )

    autenticar = AutenticarConductorBus(
        repo_empresas=repo_empresas,
        repo_conductores_bus=repo_conductores,
        gestor_jwt=gestor_jwt,
    )

    # Empresa en pendiente_pago -> bloqueado
    with pytest.raises(ErrorAutorizacion) as exc_inactiva:
        await autenticar.ejecutar(cedula="10203040", codigo_empresa="BUS-SUR123")
    assert exc_inactiva.value.codigo == "SUSCRIPCION_EMPRESA_INACTIVA"

    # Código inexistente -> bloqueado
    with pytest.raises(ErrorAutorizacion) as exc_codigo:
        await autenticar.ejecutar(cedula="10203040", codigo_empresa="BUS-NOEXIS")
    assert exc_codigo.value.codigo == "CODIGO_EMPRESA_INVALIDO"

    # Activar suscripción -> permite acceso y emite JWT con rol conductor_bus y empresa_id
    empresa.activar_suscripcion(datetime.now(UTC) + timedelta(days=30))
    await repo_empresas.actualizar(empresa)

    sesion = await autenticar.ejecutar(cedula="10203040", codigo_empresa="bus-sur123")
    assert sesion.empresa_id == empresa.id
    claims = gestor_jwt.decodificar_token(sesion.tokens.token_acceso)
    assert claims.rol_activo == RolUsuario.CONDUCTOR_BUS.value
    assert claims.empresa_id == empresa.id


@pytest.mark.asyncio
async def test_webhook_wompi_idempotente_y_validacion_firma_hmac(
    configuracion_pruebas: Configuracion,
) -> None:
    repo_empresas = RepoEmpresasMemoria()
    repo_suscripciones = RepoSuscripcionesMemoria()
    pasarela = AdaptadorPasarelaWompi(configuracion_pruebas)

    empresa = Empresa(
        razon_social="Transportes Norte",
        nit="901000111-3",
        codigo_empresa="BUS-NOR001",
        correo="pagos@transnorte.co",
        telefono="3110000000",
        direccion="Cra 15",
    )
    await repo_empresas.crear(empresa)

    iniciar_checkout = IniciarCheckoutWompi(
        repo_empresas=repo_empresas,
        repo_suscripciones=repo_suscripciones,
        pasarela_pago=pasarela,
        configuracion=configuracion_pruebas,
    )
    checkout_res = await iniciar_checkout.ejecutar(empresa.id, monto_cop=150000)
    referencia = checkout_res.suscripcion.referencia_pago

    procesar_webhook = ProcesarWebhookWompi(
        repo_empresas=repo_empresas,
        repo_suscripciones=repo_suscripciones,
        pasarela_pago=pasarela,
        configuracion=configuracion_pruebas,
    )

    # 1. Firma inválida -> rechaza y deja auditoría sin activar empresa
    payload_malo, checksum_malo = construir_payload_webhook_wompi(
        referencia_pago=referencia,
        estado="APPROVED",
        secreto_eventos=configuracion_pruebas.wompi_secreto_eventos,
        alterar_firma=True,
    )
    with pytest.raises(ErrorAutenticacion) as exc_firma:
        await procesar_webhook.ejecutar(payload_malo, encabezado_checksum=checksum_malo)
    assert exc_firma.value.codigo == "FIRMA_WOMPI_INVALIDA"
    assert (await repo_empresas.buscar_por_id(empresa.id)).estado_suscripcion == EstadoSuscripcionEmpresa.PENDIENTE_PAGO

    # 2. Pago DECLINED firmado -> mantiene empresa en pendiente_pago
    payload_rechazado, checksum_rechazado = construir_payload_webhook_wompi(
        referencia_pago=referencia,
        estado="DECLINED",
        secreto_eventos=configuracion_pruebas.wompi_secreto_eventos,
    )
    res_declined = await procesar_webhook.ejecutar(payload_rechazado, encabezado_checksum=checksum_rechazado)
    assert res_declined.estado_suscripcion == "rechazada"
    assert res_declined.estado_empresa == EstadoSuscripcionEmpresa.PENDIENTE_PAGO.value

    payload_monto_incorrecto, checksum = construir_payload_webhook_wompi(
        referencia_pago=referencia,
        estado="APPROVED",
        secreto_eventos=configuracion_pruebas.wompi_secreto_eventos,
        monto_centavos=1,
    )
    with pytest.raises(ErrorValidacion) as error_monto:
        await procesar_webhook.ejecutar(payload_monto_incorrecto, encabezado_checksum=checksum)
    assert error_monto.value.codigo == "WOMPI_MONTO_O_MONEDA_INVALIDOS"

    # 3. Pago APPROVED firmado -> activa empresa y fija vigencia
    payload_ok, checksum_ok = construir_payload_webhook_wompi(
        referencia_pago=referencia,
        estado="APPROVED",
        secreto_eventos=configuracion_pruebas.wompi_secreto_eventos,
    )
    res_ok = await procesar_webhook.ejecutar(payload_ok, encabezado_checksum=checksum_ok)
    assert res_ok.estado_suscripcion == "aprobada"
    assert res_ok.estado_empresa == EstadoSuscripcionEmpresa.ACTIVA.value
    assert res_ok.idempotente is False
    vigencia_inicial = (await repo_empresas.buscar_por_id(empresa.id)).suscripcion_vigente_hasta
    assert vigencia_inicial is not None

    # 4. Reenvío duplicado de APPROVED -> idempotente, no modifica vigencia
    res_dup = await procesar_webhook.ejecutar(payload_ok, encabezado_checksum=checksum_ok)
    assert res_dup.idempotente is True
    assert (await procesar_webhook.ejecutar(payload_rechazado, checksum_rechazado)).idempotente
    assert (await repo_empresas.buscar_por_id(empresa.id)).suscripcion_vigente_hasta == vigencia_inicial


@pytest.mark.asyncio
async def test_superadmin_rechazo_requiere_motivo_y_suspension_reactivacion_empresa() -> None:
    repo_usuarios = RepoUsuariosMemoria()
    repo_solicitudes = RepoSolicitudesMemoria()
    repo_empresas = RepoEmpresasMemoria()

    usuario = Usuario(correo="aspirante@busveeret.co", nombre_completo="Laura Gómez")
    await repo_usuarios.crear(usuario)
    solicitud = SolicitudAprobacion(usuario_id=usuario.id, documentos=[])
    await repo_solicitudes.crear(solicitud)

    rechazar = RechazarConductorParticular(repo_solicitudes=repo_solicitudes, repo_usuarios=repo_usuarios)
    with pytest.raises(ErrorValidacion):
        await rechazar.ejecutar(solicitud.id, superadmin_id="super-1", motivo_rechazo="   ")

    sol_rech, usr_rech = await rechazar.ejecutar(
        solicitud.id,
        superadmin_id="super-1",
        motivo_rechazo="SOAT vencido",
    )
    assert sol_rech.estado == EstadoSolicitudAprobacion.RECHAZADA
    assert sol_rech.motivo_rechazo == "SOAT vencido"
    assert usr_rech.estado_conductor_particular == EstadoConductorParticular.RECHAZADO

    empresa = Empresa(
        razon_social="Coop Buses",
        nit="900777888-9",
        codigo_empresa="BUS-COOP01",
        correo="info@coopbuses.co",
        telefono="3200000000",
        direccion="Cra 5",
    )
    empresa.activar_suscripcion(datetime.now(UTC) + timedelta(days=20))
    await repo_empresas.crear(empresa)

    suspender = SuspenderEmpresa(repo_empresas=repo_empresas)
    reactivar = ReactivarEmpresa(repo_empresas=repo_empresas)

    emp_susp = await suspender.ejecutar(empresa.id, motivo="Incumplimiento contractual")
    assert emp_susp.estado_suscripcion == EstadoSuscripcionEmpresa.SUSPENDIDA
    assert emp_susp.tiene_suscripcion_operativa() is False

    emp_react = await reactivar.ejecutar(empresa.id)
    assert emp_react.estado_suscripcion == EstadoSuscripcionEmpresa.ACTIVA
    assert emp_react.tiene_suscripcion_operativa() is True
