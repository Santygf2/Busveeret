"""Router REST de gestión de Empresas de Bus y pasarela Wompi (`/empresas`)."""

from typing import Any

from fastapi import APIRouter, Depends, Header, status

from compartido.infraestructura.persistencia import BaseDatosPostgres
from compartido.dominio.excepciones import ErrorAutorizacion
from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT
from servicios.autenticacion_core.aplicacion.casos_uso_empresas import (
    IniciarCheckoutWompi,
    ObtenerEstadoEmpresa,
    ProcesarWebhookWompi,
    RegistrarEmpresa,
)
from servicios.autenticacion_core.dominio.entidades import Empresa
from servicios.autenticacion_core.infraestructura.dependencias import (
    ContenedorCore,
    obtener_contenedor,
    requerir_roles,
)
from servicios.autenticacion_core.infraestructura.esquemas_http import (
    CheckoutWompiRespuesta,
    EmpresaRespuesta,
    EstadoEmpresaDetalleRespuesta,
    IniciarCheckoutWompiPeticion,
    RegistrarEmpresaPeticion,
    RegistrarEmpresaRespuesta,
    SuscripcionResumenRespuesta,
    WebhookWompiRespuesta,
)
from servicios.autenticacion_core.infraestructura.routers.autenticacion import (
    mapear_tokens,
    mapear_usuario,
)

router = APIRouter(prefix="/empresas", tags=["Empresas y Suscripción Wompi"])


def mapear_empresa(e: Empresa) -> EmpresaRespuesta:
    return EmpresaRespuesta(
        id=e.id,
        razon_social=e.razon_social,
        nit=e.nit,
        codigo_empresa=e.codigo_empresa,
        correo=e.correo,
        telefono=e.telefono,
        direccion=e.direccion,
        estado_suscripcion=e.estado_suscripcion,
        suscripcion_vigente_hasta=e.suscripcion_vigente_hasta,
        motivo_suspension=e.motivo_suspension,
    )


@router.post(
    "/registro",
    response_model=RegistrarEmpresaRespuesta,
    status_code=status.HTTP_201_CREATED,
    summary="Registrar Empresa de Bus y generar código único corporativo",
    description=(
        "Registra la empresa en estado `pendiente_pago`, genera un `codigo_empresa` irrepetible "
        "y crea la cuenta administrativa (`admin_empresa`)."
    ),
)
async def registrar_empresa(
    peticion: RegistrarEmpresaPeticion,
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> RegistrarEmpresaRespuesta:
    caso_uso = RegistrarEmpresa(
        repo_empresas=contenedor.repo_empresas,
        repo_usuarios=contenedor.repo_usuarios,
        gestor_jwt=contenedor.gestor_jwt,
    )
    resultado = await caso_uso.ejecutar(
        razon_social=peticion.razon_social,
        nit=peticion.nit,
        correo_corporativo=peticion.correo_corporativo,
        contrasena=peticion.contrasena,
        telefono=peticion.telefono,
        direccion=peticion.direccion,
    )
    return RegistrarEmpresaRespuesta(
        empresa=mapear_empresa(resultado.empresa),
        usuario_admin=mapear_usuario(resultado.usuario_admin),
        tokens=mapear_tokens(resultado.tokens),
    )


@router.post(
    "/suscripcion/checkout",
    response_model=CheckoutWompiRespuesta,
    status_code=status.HTTP_201_CREATED,
    summary="Iniciar pago de suscripción empresarial en Wompi (COP)",
    description="Genera referencia única, firma de integridad y URL de checkout Wompi para la empresa autenticada.",
)
async def iniciar_checkout_wompi(
    peticion: IniciarCheckoutWompiPeticion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> CheckoutWompiRespuesta:
    if not datos_token.empresa_id:
        raise ErrorAutorizacion("La cuenta no está vinculada a ninguna empresa.")

    caso_uso = IniciarCheckoutWompi(
        repo_empresas=contenedor.repo_empresas,
        repo_suscripciones=contenedor.repo_suscripciones,
        pasarela_pago=contenedor.pasarela_pago,
        configuracion=contenedor.configuracion,
    )
    resultado = await caso_uso.ejecutar(
        empresa_id=datos_token.empresa_id,
        monto_cop=peticion.monto_cop,
    )
    return CheckoutWompiRespuesta(
        suscripcion_id=resultado.suscripcion.id,
        referencia_pago=resultado.checkout.referencia_pago,
        monto_cop=resultado.checkout.monto_cop,
        monto_centavos=resultado.checkout.monto_centavos,
        moneda=resultado.checkout.moneda,
        llave_publica=resultado.checkout.llave_publica,
        firma_integridad=resultado.checkout.firma_integridad,
        url_checkout=resultado.checkout.url_checkout,
        url_redireccion=resultado.checkout.url_redireccion,
        estado=resultado.suscripcion.estado,
    )


@router.post(
    "/webhooks/wompi",
    response_model=WebhookWompiRespuesta,
    summary="Recibir webhook firmado de eventos de Wompi",
    description=(
        "Valida la firma criptográfica de Wompi y activa la suscripción de forma idempotente "
        "cuando la transacción es `APPROVED`."
    ),
)
async def recibir_webhook_wompi(
    payload: dict[str, Any],
    x_event_checksum: str | None = Header(default=None, alias="X-Event-Checksum"),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> WebhookWompiRespuesta:
    caso_uso = ProcesarWebhookWompi(
        repo_empresas=contenedor.repo_empresas,
        repo_suscripciones=contenedor.repo_suscripciones,
        pasarela_pago=contenedor.pasarela_pago,
        configuracion=contenedor.configuracion,
    )
    async def procesar():
        return await caso_uso.ejecutar(payload=payload, encabezado_checksum=x_event_checksum)

    if isinstance(contenedor.base_datos, BaseDatosPostgres):
        async with contenedor.base_datos.transaccion() as conexion:
            await conexion.execute("SELECT pg_advisory_xact_lock(19740627)")
            resultado = await procesar()
    else:
        resultado = await procesar()
    return WebhookWompiRespuesta(
        referencia_pago=resultado.referencia_pago,
        estado_suscripcion=resultado.estado_suscripcion,
        estado_empresa=resultado.estado_empresa,
        idempotente=resultado.idempotente,
    )


@router.get(
    "/mi-empresa",
    response_model=EstadoEmpresaDetalleRespuesta,
    summary="Consultar estado de mi empresa y suscripciones Wompi",
)
async def obtener_mi_empresa(
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.ADMIN_EMPRESA)),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> EstadoEmpresaDetalleRespuesta:
    if not datos_token.empresa_id:
        raise ErrorAutorizacion("La cuenta no está vinculada a ninguna empresa.")

    caso_uso = ObtenerEstadoEmpresa(
        repo_empresas=contenedor.repo_empresas,
        repo_suscripciones=contenedor.repo_suscripciones,
    )
    empresa, suscripciones = await caso_uso.ejecutar(datos_token.empresa_id)
    return EstadoEmpresaDetalleRespuesta(
        empresa=mapear_empresa(empresa),
        suscripciones=[
            SuscripcionResumenRespuesta(
                id=s.id,
                referencia_pago=s.referencia_pago,
                transaccion_wompi_id=s.transaccion_wompi_id,
                monto_cop=s.monto_cop,
                estado=s.estado,
                vigente_hasta=s.vigente_hasta,
                creada_en=s.creada_en,
            )
            for s in suscripciones
        ],
    )
