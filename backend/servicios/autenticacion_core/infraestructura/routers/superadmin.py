"""Router REST exclusivo del panel in-app de SuperAdmin (`/superadmin`)."""

from fastapi import APIRouter, Depends, Query

from compartido.dominio.roles import (
    EstadoSolicitudAprobacion,
    EstadoSuscripcionEmpresa,
    RolUsuario,
)
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT
from servicios.autenticacion_core.aplicacion.casos_uso_superadmin import (
    AprobarConductorParticular,
    ListarEmpresasSuperAdmin,
    ListarSolicitudesAprobacion,
    ReactivarEmpresa,
    RechazarConductorParticular,
    SuspenderEmpresa,
)
from servicios.autenticacion_core.infraestructura.dependencias import (
    ContenedorCore,
    obtener_contenedor,
    requerir_roles,
)
from servicios.autenticacion_core.infraestructura.esquemas_http import (
    DecisionSolicitudRespuesta,
    EmpresaRespuesta,
    RechazarSolicitudPeticion,
    SolicitudAprobacionRespuesta,
    SuspenderEmpresaPeticion,
)
from servicios.autenticacion_core.infraestructura.routers.autenticacion import (
    mapear_solicitud,
    mapear_usuario,
)
from servicios.autenticacion_core.infraestructura.routers.empresas import mapear_empresa

router = APIRouter(prefix="/superadmin", tags=["Panel SuperAdmin"])


@router.get(
    "/solicitudes-conductores",
    response_model=list[SolicitudAprobacionRespuesta],
    summary="Listar solicitudes de Conductores Particulares",
    description="Permite al SuperAdmin consultar solicitudes documentales filtrando opcionalmente por estado.",
)
async def listar_solicitudes_conductores(
    estado: EstadoSolicitudAprobacion | None = Query(
        default=None,
        description="Filtro opcional: 'pendiente', 'aprobada' o 'rechazada'.",
    ),
    _: DatosTokenJWT = Depends(requerir_roles(RolUsuario.SUPERADMIN)),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> list[SolicitudAprobacionRespuesta]:
    caso_uso = ListarSolicitudesAprobacion(repo_solicitudes=contenedor.repo_solicitudes)
    solicitudes = await caso_uso.ejecutar(estado=estado.value if estado else None)
    return [mapear_solicitud(s) for s in solicitudes]


@router.post(
    "/solicitudes-conductores/{solicitud_id}/aprobar",
    response_model=DecisionSolicitudRespuesta,
    summary="Aprobar Conductor Particular",
    description="Aprueba los certificados y habilita al usuario para alternar al dashboard de `conductor_particular`.",
)
async def aprobar_conductor_particular(
    solicitud_id: str,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.SUPERADMIN)),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> DecisionSolicitudRespuesta:
    caso_uso = AprobarConductorParticular(
        repo_solicitudes=contenedor.repo_solicitudes,
        repo_usuarios=contenedor.repo_usuarios,
    )
    solicitud, usuario = await caso_uso.ejecutar(
        solicitud_id=solicitud_id,
        superadmin_id=datos_token.usuario_id,
    )
    return DecisionSolicitudRespuesta(
        solicitud=mapear_solicitud(solicitud),
        usuario=mapear_usuario(usuario),
    )


@router.post(
    "/solicitudes-conductores/{solicitud_id}/rechazar",
    response_model=DecisionSolicitudRespuesta,
    summary="Rechazar Conductor Particular con motivo obligatorio",
)
async def rechazar_conductor_particular(
    solicitud_id: str,
    peticion: RechazarSolicitudPeticion,
    datos_token: DatosTokenJWT = Depends(requerir_roles(RolUsuario.SUPERADMIN)),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> DecisionSolicitudRespuesta:
    caso_uso = RechazarConductorParticular(
        repo_solicitudes=contenedor.repo_solicitudes,
        repo_usuarios=contenedor.repo_usuarios,
    )
    solicitud, usuario = await caso_uso.ejecutar(
        solicitud_id=solicitud_id,
        superadmin_id=datos_token.usuario_id,
        motivo_rechazo=peticion.motivo_rechazo,
    )
    return DecisionSolicitudRespuesta(
        solicitud=mapear_solicitud(solicitud),
        usuario=mapear_usuario(usuario),
    )


@router.get(
    "/empresas",
    response_model=list[EmpresaRespuesta],
    summary="Listar empresas registradas y su estado de suscripción Wompi",
)
async def listar_empresas(
    estado: EstadoSuscripcionEmpresa | None = Query(
        default=None,
        description="Filtro opcional: 'pendiente_pago', 'activa', 'vencida' o 'suspendida'.",
    ),
    _: DatosTokenJWT = Depends(requerir_roles(RolUsuario.SUPERADMIN)),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> list[EmpresaRespuesta]:
    caso_uso = ListarEmpresasSuperAdmin(repo_empresas=contenedor.repo_empresas)
    empresas = await caso_uso.ejecutar(estado=estado.value if estado else None)
    return [mapear_empresa(e) for e in empresas]


@router.post(
    "/empresas/{empresa_id}/suspender",
    response_model=EmpresaRespuesta,
    summary="Suspender una empresa de bus",
    description="Bloquea el acceso del dashboard de la empresa y de todos sus conductores hasta su reactivación.",
)
async def suspender_empresa(
    empresa_id: str,
    peticion: SuspenderEmpresaPeticion,
    _: DatosTokenJWT = Depends(requerir_roles(RolUsuario.SUPERADMIN)),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> EmpresaRespuesta:
    caso_uso = SuspenderEmpresa(repo_empresas=contenedor.repo_empresas)
    empresa = await caso_uso.ejecutar(empresa_id=empresa_id, motivo=peticion.motivo)
    return mapear_empresa(empresa)


@router.post(
    "/empresas/{empresa_id}/reactivar",
    response_model=EmpresaRespuesta,
    summary="Reactivar una empresa previamente suspendida",
)
async def reactivar_empresa(
    empresa_id: str,
    _: DatosTokenJWT = Depends(requerir_roles(RolUsuario.SUPERADMIN)),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> EmpresaRespuesta:
    caso_uso = ReactivarEmpresa(repo_empresas=contenedor.repo_empresas)
    empresa = await caso_uso.ejecutar(empresa_id=empresa_id)
    return mapear_empresa(empresa)
