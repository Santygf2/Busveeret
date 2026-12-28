"""Casos de uso de registro de empresas de bus, código único y suscripción Wompi (COP)."""

from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
import secrets
import string
from typing import Any
import uuid

from compartido.configuracion import Configuracion
from compartido.dominio.excepciones import (
    ErrorAutenticacion,
    ErrorAutorizacion,
    ErrorConflicto,
    ErrorNoEncontrado,
    ErrorValidacion,
)
from compartido.dominio.roles import EstadoSuscripcionEmpresa, RolUsuario
from compartido.infraestructura.seguridad_jwt import (
    GestorJWT,
    ParTokensJWT,
    generar_hash_contrasena,
)
from servicios.autenticacion_core.aplicacion.casos_uso_auth import (
    normalizar_correo,
    validar_contrasena_segura,
)
from servicios.autenticacion_core.dominio.entidades import (
    Empresa,
    SuscripcionWompi,
    Usuario,
)
from servicios.autenticacion_core.dominio.puertos import (
    DatosCheckoutWompi,
    PuertoPasarelaPago,
    PuertoRepositorioEmpresas,
    PuertoRepositorioSuscripcionesWompi,
    PuertoRepositorioUsuarios,
)

ALFABETO_CODIGO = string.ascii_uppercase + string.digits


def generar_codigo_empresa_aleatorio() -> str:
    """Genera un código corporativo legible y único con prefijo BUS-."""
    sufijo = "".join(secrets.choice(ALFABETO_CODIGO) for _ in range(6))
    return f"BUS-{sufijo}"


@dataclass(frozen=True)
class ResultadoRegistroEmpresa:
    """Resultado de registrar una empresa de bus con su administrador y código único."""

    empresa: Empresa
    usuario_admin: Usuario
    tokens: ParTokensJWT


@dataclass(frozen=True)
class ResultadoCheckoutWompi:
    """Resultado al iniciar el checkout de suscripción Wompi."""

    suscripcion: SuscripcionWompi
    checkout: DatosCheckoutWompi


@dataclass(frozen=True)
class ResultadoWebhookWompi:
    """Resultado estructurado del procesamiento de un evento webhook Wompi."""

    referencia_pago: str
    estado_suscripcion: str
    estado_empresa: str
    idempotente: bool


class RegistrarEmpresa:
    """Registra una empresa de transporte público en estado `pendiente_pago` y crea su código único."""

    def __init__(
        self,
        repo_empresas: PuertoRepositorioEmpresas,
        repo_usuarios: PuertoRepositorioUsuarios,
        gestor_jwt: GestorJWT,
    ) -> None:
        self._repo_empresas = repo_empresas
        self._repo_usuarios = repo_usuarios
        self._gestor_jwt = gestor_jwt

    async def ejecutar(
        self,
        razon_social: str,
        nit: str,
        correo_corporativo: str,
        contrasena: str,
        telefono: str,
        direccion: str,
    ) -> ResultadoRegistroEmpresa:
        nit_limpio = nit.strip()
        correo_limpio = normalizar_correo(correo_corporativo)
        validar_contrasena_segura(contrasena)

        if await self._repo_empresas.buscar_por_nit(nit_limpio) is not None:
            raise ErrorConflicto(
                f"Ya existe una empresa registrada con el NIT '{nit_limpio}'.",
                codigo="NIT_DUPLICADO",
            )

        if await self._repo_usuarios.buscar_por_correo(correo_limpio) is not None:
            raise ErrorConflicto(
                "El correo corporativo ya está registrado en la plataforma.",
                codigo="CORREO_DUPLICADO",
            )

        codigo_empresa = await self._generar_codigo_unico()
        empresa = Empresa(
            razon_social=razon_social.strip(),
            nit=nit_limpio,
            codigo_empresa=codigo_empresa,
            correo=correo_limpio,
            telefono=telefono.strip(),
            direccion=direccion.strip(),
            estado_suscripcion=EstadoSuscripcionEmpresa.PENDIENTE_PAGO,
        )
        empresa = await self._repo_empresas.crear(empresa)

        usuario_admin = Usuario(
            correo=correo_limpio,
            nombre_completo=razon_social.strip(),
            hash_contrasena=generar_hash_contrasena(contrasena),
            roles_habilitados=[RolUsuario.ADMIN_EMPRESA],
            rol_activo=RolUsuario.ADMIN_EMPRESA,
            empresa_id=empresa.id,
        )
        usuario_admin = await self._repo_usuarios.crear(usuario_admin)

        tokens = self._gestor_jwt.emitir_par_tokens(
            usuario_id=usuario_admin.id,
            roles_habilitados=[r.value for r in usuario_admin.roles_habilitados],
            rol_activo=usuario_admin.rol_activo.value,
            empresa_id=empresa.id,
        )
        return ResultadoRegistroEmpresa(
            empresa=empresa,
            usuario_admin=usuario_admin,
            tokens=tokens,
        )

    async def _generar_codigo_unico(self) -> str:
        for _ in range(10):
            candidato = generar_codigo_empresa_aleatorio()
            if await self._repo_empresas.buscar_por_codigo(candidato) is None:
                return candidato
        raise ErrorConflicto(
            "No fue posible generar un código único de empresa tras varios intentos.",
            codigo="ERROR_GENERACION_CODIGO",
        )


class IniciarCheckoutWompi:
    """Inicia una transacción de suscripción COP en Wompi para una empresa registrada."""

    def __init__(
        self,
        repo_empresas: PuertoRepositorioEmpresas,
        repo_suscripciones: PuertoRepositorioSuscripcionesWompi,
        pasarela_pago: PuertoPasarelaPago,
        configuracion: Configuracion,
    ) -> None:
        self._repo_empresas = repo_empresas
        self._repo_suscripciones = repo_suscripciones
        self._pasarela_pago = pasarela_pago
        self._configuracion = configuracion

    async def ejecutar(
        self,
        empresa_id: str,
        monto_cop: int | None = None,
    ) -> ResultadoCheckoutWompi:
        empresa = await self._repo_empresas.buscar_por_id(empresa_id)
        if empresa is None:
            raise ErrorNoEncontrado("Empresa no encontrada.", codigo="EMPRESA_NO_ENCONTRADA")

        if empresa.estado_suscripcion == EstadoSuscripcionEmpresa.SUSPENDIDA:
            raise ErrorAutorizacion(
                "No es posible iniciar pagos mientras la empresa esté suspendida por SuperAdmin.",
                codigo="EMPRESA_SUSPENDIDA",
            )

        monto_final = self._configuracion.wompi_monto_suscripcion_cop
        if monto_cop is not None and monto_cop != monto_final:
            raise ErrorValidacion("El monto solicitado debe coincidir con el precio de la suscripción.")
        if monto_final <= 0:
            raise ErrorValidacion("El monto de suscripción en COP debe ser mayor a cero.")

        referencia = f"BUSV-{empresa.codigo_empresa}-{uuid.uuid4().hex[:8].upper()}"
        datos_checkout = await self._pasarela_pago.crear_transaccion_checkout(
            referencia_pago=referencia,
            monto_cop=monto_final,
            correo_cliente=empresa.correo,
        )

        suscripcion = SuscripcionWompi(
            empresa_id=empresa.id,
            referencia_pago=referencia,
            monto_cop=monto_final,
            estado="pendiente",
            url_checkout=datos_checkout.url_checkout,
        )
        suscripcion.registrar_auditoria(
            evento="checkout_iniciado",
            detalle=f"Checkout Wompi creado por {monto_final} COP.",
        )
        suscripcion = await self._repo_suscripciones.crear(suscripcion)

        return ResultadoCheckoutWompi(suscripcion=suscripcion, checkout=datos_checkout)


class ProcesarWebhookWompi:
    """Procesa de forma idempotente webhooks firmados de Wompi para activar suscripciones."""

    def __init__(
        self,
        repo_empresas: PuertoRepositorioEmpresas,
        repo_suscripciones: PuertoRepositorioSuscripcionesWompi,
        pasarela_pago: PuertoPasarelaPago,
        configuracion: Configuracion,
    ) -> None:
        self._repo_empresas = repo_empresas
        self._repo_suscripciones = repo_suscripciones
        self._pasarela_pago = pasarela_pago
        self._configuracion = configuracion

    async def ejecutar(
        self,
        payload: dict[str, Any],
        encabezado_checksum: str | None = None,
    ) -> ResultadoWebhookWompi:
        if not self._configuracion.wompi_habilitado:
            raise ErrorValidacion("Wompi está deshabilitado.", codigo="WOMPI_DESHABILITADO")
        if not self._pasarela_pago.validar_firma_webhook(payload, encabezado_checksum):
            raise ErrorAutenticacion(
                "La firma criptográfica del webhook de Wompi no coincide.",
                codigo="FIRMA_WOMPI_INVALIDA",
            )
        transaccion = payload.get("data", {}).get("transaction")
        if not isinstance(transaccion, dict) or not transaccion.get("id"):
            raise ErrorValidacion("El webhook no identifica una transacción.")
        transaccion_id = str(transaccion["id"])
        if self._configuracion.wompi_verificar_transaccion:
            ambiente = "test" if "sandbox.wompi.co" in self._configuracion.wompi_url_base else "prod"
            if payload.get("event") != "transaction.updated" or payload.get("environment") != ambiente:
                raise ErrorValidacion("El evento o ambiente de Wompi no coincide.")
            propiedades = payload["signature"]["properties"]
            if "transaction.id" not in propiedades:
                raise ErrorAutenticacion("La firma no cubre el ID de la transacción.")
            transaccion = await self._pasarela_pago.consultar_transaccion(transaccion_id)
        referencia_pago = str(transaccion.get("reference", "")).strip()
        estado_wompi = str(transaccion.get("status", "")).strip().upper()
        if not referencia_pago:
            raise ErrorValidacion(
                "El webhook de Wompi no contiene una referencia de pago válida.",
                codigo="WEBHOOK_SIN_REFERENCIA",
            )
        suscripcion = await self._repo_suscripciones.buscar_por_referencia(referencia_pago)
        if suscripcion is None:
            raise ErrorNoEncontrado("No existe una suscripción registrada para esta referencia.",
                                    codigo="SUSCRIPCION_NO_ENCONTRADA")
        if transaccion.get("currency") != "COP" or transaccion.get("amount_in_cents") != suscripcion.monto_cop * 100:
            raise ErrorValidacion("La moneda o el monto no coinciden con el checkout.",
                                  codigo="WOMPI_MONTO_O_MONEDA_INVALIDOS")

        empresa = await self._repo_empresas.buscar_por_id(suscripcion.empresa_id)
        if empresa is None:
            raise ErrorNoEncontrado("Empresa asociada a la suscripción no encontrada.")

        # Idempotencia: si ya fue aprobada anteriormente, no reprocesar ni extender vigencia doble
        if suscripcion.estado == "aprobada":
            suscripcion.registrar_auditoria(
                evento="webhook_duplicado_ignorado",
                detalle=f"Webhook APPROVED duplicado para transacción {transaccion_id} ignorado por idempotencia.",
            )
            await self._repo_suscripciones.actualizar(suscripcion)
            return ResultadoWebhookWompi(
                referencia_pago=referencia_pago,
                estado_suscripcion=suscripcion.estado,
                estado_empresa=empresa.estado_suscripcion.value,
                idempotente=True,
            )

        suscripcion.transaccion_wompi_id = transaccion_id
        suscripcion.payload_webhook = payload

        if estado_wompi == "APPROVED":
            ahora = datetime.now(UTC)
            # Renovar antes de tiempo no debe quitar los días que ya se pagaron.
            inicio = ahora
            if empresa.suscripcion_vigente_hasta is not None:
                vigente_actual = empresa.suscripcion_vigente_hasta
                if vigente_actual.tzinfo is None:
                    vigente_actual = vigente_actual.replace(tzinfo=UTC)
                inicio = max(ahora, vigente_actual)
            vigente_hasta = inicio + timedelta(days=self._configuracion.wompi_dias_vigencia_suscripcion)
            suscripcion.estado = "aprobada"
            suscripcion.vigente_hasta = vigente_hasta
            suscripcion.registrar_auditoria(
                evento="pago_aprobado",
                detalle=f"Suscripción activada hasta {vigente_hasta.isoformat()}.",
            )
            await self._repo_suscripciones.actualizar(suscripcion)

            if empresa.estado_suscripcion != EstadoSuscripcionEmpresa.SUSPENDIDA:
                empresa.activar_suscripcion(vigente_hasta)
                await self._repo_empresas.actualizar(empresa)
        else:
            mapa_estados = {
                "DECLINED": "rechazada",
                "VOIDED": "anulada",
                "ERROR": "error",
            }
            suscripcion.estado = mapa_estados.get(estado_wompi, "rechazada")
            suscripcion.registrar_auditoria(
                evento="pago_no_aprobado",
                detalle=f"Wompi reportó estado '{estado_wompi}'. La empresa permanece sin activar.",
                payload=payload,
            )
            await self._repo_suscripciones.actualizar(suscripcion)

        return ResultadoWebhookWompi(
            referencia_pago=referencia_pago,
            estado_suscripcion=suscripcion.estado,
            estado_empresa=empresa.estado_suscripcion.value,
            idempotente=False,
        )


class ObtenerEstadoEmpresa:
    """Consulta los datos operativos y suscripciones de una empresa."""

    def __init__(
        self,
        repo_empresas: PuertoRepositorioEmpresas,
        repo_suscripciones: PuertoRepositorioSuscripcionesWompi,
    ) -> None:
        self._repo_empresas = repo_empresas
        self._repo_suscripciones = repo_suscripciones

    async def ejecutar(self, empresa_id: str) -> tuple[Empresa, list[SuscripcionWompi]]:
        empresa = await self._repo_empresas.buscar_por_id(empresa_id)
        if empresa is None:
            raise ErrorNoEncontrado("Empresa no encontrada.", codigo="EMPRESA_NO_ENCONTRADA")
        suscripciones = await self._repo_suscripciones.listar_por_empresa(empresa.id)
        return empresa, suscripciones
