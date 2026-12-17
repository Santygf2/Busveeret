"""Router REST de autenticación multi-rol (`/autenticacion`)."""

from fastapi import APIRouter, Depends, File, UploadFile, status

from compartido.dominio.excepciones import ErrorNoEncontrado
from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT, ParTokensJWT
from servicios.autenticacion_core.aplicacion.casos_uso_auth import (
    AlternarPerfilUsuario,
    AutenticarConductorBus,
    CerrarSesion,
    IniciarSesionCorreo,
    IniciarSesionOAuth,
    RefrescarSesion,
    RegistrarUsuarioGeneral,
    SolicitarCodigoOTP,
)
from servicios.autenticacion_core.aplicacion.casos_uso_superadmin import (
    ArchivoCertificadoEntrada,
    EnviarSolicitudConductorParticular,
)
from servicios.autenticacion_core.dominio.entidades import SolicitudAprobacion, Usuario
from servicios.autenticacion_core.infraestructura.dependencias import (
    ContenedorCore,
    obtener_contenedor,
    obtener_token_actual,
    requerir_roles,
)
from servicios.autenticacion_core.infraestructura.esquemas_http import (
    AlternarPerfilPeticion,
    DocumentoCertificadoRespuesta,
    IniciarSesionConductorBusPeticion,
    IniciarSesionCorreoPeticion,
    IniciarSesionOAuthPeticion,
    MensajeRespuesta,
    RefrescarTokenPeticion,
    RegistrarUsuarioPeticion,
    SesionConductorBusRespuesta,
    SesionUsuarioRespuesta,
    SolicitarOTPPeticion,
    SolicitarOTPRespuesta,
    SolicitudAprobacionRespuesta,
    TokensRespuesta,
    UsuarioRespuesta,
)

router = APIRouter(prefix="/autenticacion", tags=["Autenticación Multi-rol"])


def mapear_usuario(u: Usuario) -> UsuarioRespuesta:
    return UsuarioRespuesta(
        id=u.id,
        correo=u.correo,
        nombre_completo=u.nombre_completo,
        roles_habilitados=u.roles_habilitados,
        rol_activo=u.rol_activo,
        estado_conductor_particular=u.estado_conductor_particular,
        empresa_id=u.empresa_id,
        activo=u.activo,
    )


def mapear_tokens(t: ParTokensJWT) -> TokensRespuesta:
    return TokensRespuesta(
        token_acceso=t.token_acceso,
        token_refresco=t.token_refresco,
        tipo_token=t.tipo_token,
        expira_en_segundos=t.expira_en_segundos,
    )


def mapear_solicitud(s: SolicitudAprobacion) -> SolicitudAprobacionRespuesta:
    return SolicitudAprobacionRespuesta(
        id=s.id,
        usuario_id=s.usuario_id,
        documentos=[
            DocumentoCertificadoRespuesta(
                tipo=d.tipo,
                url=d.url,
                hash_sha256=d.hash_sha256,
                nombre_archivo=d.nombre_archivo,
            )
            for d in s.documentos
        ],
        estado=s.estado,
        motivo_rechazo=s.motivo_rechazo,
        revisado_por=s.revisado_por,
        fecha_revision=s.fecha_revision,
        creada_en=s.creada_en,
    )


@router.post(
    "/otp/solicitar",
    response_model=SolicitarOTPRespuesta,
    summary="Solicitar código OTP al correo electrónico",
    description="Genera un código OTP temporal almacenado en Redis con TTL para registro o login corporativo.",
)
async def solicitar_otp(
    peticion: SolicitarOTPPeticion,
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> SolicitarOTPRespuesta:
    caso_uso = SolicitarCodigoOTP(
        almacen_otp=contenedor.almacen_otp_sesiones,
        notificador_otp=contenedor.notificador_otp,
        configuracion=contenedor.configuracion,
    )
    ttl = await caso_uso.ejecutar(peticion.correo)
    return SolicitarOTPRespuesta(
        mensaje="Código OTP enviado correctamente al correo electrónico.",
        expira_en_segundos=ttl,
    )


@router.post(
    "/registro",
    response_model=SesionUsuarioRespuesta,
    status_code=status.HTTP_201_CREATED,
    summary="Registrar cuenta general (Pasajero / futuro Conductor Particular)",
    description="Crea una cuenta con rol base `pasajero` validando unicidad de correo y código OTP vigente.",
)
async def registrar_usuario(
    peticion: RegistrarUsuarioPeticion,
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> SesionUsuarioRespuesta:
    caso_uso = RegistrarUsuarioGeneral(
        repo_usuarios=contenedor.repo_usuarios,
        almacen_otp=contenedor.almacen_otp_sesiones,
        gestor_jwt=contenedor.gestor_jwt,
    )
    resultado = await caso_uso.ejecutar(
        correo=peticion.correo,
        contrasena=peticion.contrasena,
        nombre_completo=peticion.nombre_completo,
        codigo_otp=peticion.codigo_otp,
    )
    return SesionUsuarioRespuesta(
        usuario=mapear_usuario(resultado.usuario),
        tokens=mapear_tokens(resultado.tokens),
    )


@router.post(
    "/iniciar-sesion",
    response_model=SesionUsuarioRespuesta,
    summary="Iniciar sesión con correo y contraseña",
    description=(
        "Autentica cuentas de Pasajero/Conductor Particular, Administrador de Empresa "
        "(requiere OTP válido) y SuperAdmin."
    ),
)
async def iniciar_sesion_correo(
    peticion: IniciarSesionCorreoPeticion,
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> SesionUsuarioRespuesta:
    caso_uso = IniciarSesionCorreo(
        repo_usuarios=contenedor.repo_usuarios,
        repo_empresas=contenedor.repo_empresas,
        almacen_otp=contenedor.almacen_otp_sesiones,
        gestor_jwt=contenedor.gestor_jwt,
    )
    resultado = await caso_uso.ejecutar(
        correo=peticion.correo,
        contrasena=peticion.contrasena,
        codigo_otp=peticion.codigo_otp,
    )
    return SesionUsuarioRespuesta(
        usuario=mapear_usuario(resultado.usuario),
        tokens=mapear_tokens(resultado.tokens),
    )


@router.post(
    "/oauth",
    response_model=SesionUsuarioRespuesta,
    summary="Iniciar sesión o vincular cuenta con OAuth (Google / Apple)",
)
async def iniciar_sesion_oauth(
    peticion: IniciarSesionOAuthPeticion,
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> SesionUsuarioRespuesta:
    caso_uso = IniciarSesionOAuth(
        repo_usuarios=contenedor.repo_usuarios,
        repo_empresas=contenedor.repo_empresas,
        proveedor_oauth=contenedor.proveedor_oauth,
        gestor_jwt=contenedor.gestor_jwt,
    )
    resultado = await caso_uso.ejecutar(
        proveedor=peticion.proveedor,
        token_id=peticion.token_id,
    )
    return SesionUsuarioRespuesta(
        usuario=mapear_usuario(resultado.usuario),
        tokens=mapear_tokens(resultado.tokens),
    )


@router.post(
    "/conductor-bus",
    response_model=SesionConductorBusRespuesta,
    summary="Inicio de sesión de Conductor de Bus (cédula + código único de empresa)",
    description=(
        "Autentica únicamente con cédula y código único de empresa, validando que la empresa "
        "tenga suscripción activa en Wompi."
    ),
)
async def iniciar_sesion_conductor_bus(
    peticion: IniciarSesionConductorBusPeticion,
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> SesionConductorBusRespuesta:
    caso_uso = AutenticarConductorBus(
        repo_empresas=contenedor.repo_empresas,
        repo_conductores_bus=contenedor.repo_conductores_bus,
        gestor_jwt=contenedor.gestor_jwt,
    )
    resultado = await caso_uso.ejecutar(
        cedula=peticion.cedula,
        codigo_empresa=peticion.codigo_empresa,
    )
    return SesionConductorBusRespuesta(
        conductor_id=resultado.conductor_id,
        nombre=resultado.nombre,
        cedula=resultado.cedula,
        empresa_id=resultado.empresa_id,
        codigo_empresa=resultado.codigo_empresa,
        tokens=mapear_tokens(resultado.tokens),
    )


@router.post(
    "/alternar-perfil",
    response_model=SesionUsuarioRespuesta,
    summary="Alternar perfil activo (Pasajero <-> Conductor Particular)",
    description=(
        "Permite cambiar el dashboard activo sin cerrar sesión. Para activar `conductor_particular` "
        "la cuenta debe haber sido aprobada previamente por SuperAdmin."
    ),
)
async def alternar_perfil(
    peticion: AlternarPerfilPeticion,
    datos_token: DatosTokenJWT = Depends(
        requerir_roles(RolUsuario.PASAJERO, RolUsuario.CONDUCTOR_PARTICULAR)
    ),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> SesionUsuarioRespuesta:
    caso_uso = AlternarPerfilUsuario(
        repo_usuarios=contenedor.repo_usuarios,
        gestor_jwt=contenedor.gestor_jwt,
    )
    resultado = await caso_uso.ejecutar(
        usuario_id=datos_token.usuario_id,
        rol_destino=peticion.rol_destino,
    )
    return SesionUsuarioRespuesta(
        usuario=mapear_usuario(resultado.usuario),
        tokens=mapear_tokens(resultado.tokens),
    )


@router.post(
    "/solicitud-conductor-particular",
    response_model=SolicitudAprobacionRespuesta,
    status_code=status.HTTP_201_CREATED,
    summary="Enviar certificados para aprobación de Conductor Particular",
    description=(
        "Recibe licencia, SOAT, tarjeta de propiedad, antecedentes y foto; los almacena "
        "detrás de `PuertoAlmacenamientoArchivos` y crea la solicitud para SuperAdmin."
    ),
)
async def enviar_solicitud_conductor_particular(
    licencia: UploadFile = File(..., description="Imagen o PDF de licencia de conducción."),
    soat: UploadFile = File(..., description="Imagen o PDF del SOAT vigente."),
    tarjeta_propiedad: UploadFile = File(..., description="Imagen o PDF de tarjeta de propiedad."),
    antecedentes: UploadFile = File(..., description="Certificado de antecedentes."),
    foto: UploadFile = File(..., description="Foto del aspirante a conductor."),
    datos_token: DatosTokenJWT = Depends(
        requerir_roles(RolUsuario.PASAJERO, RolUsuario.CONDUCTOR_PARTICULAR)
    ),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> SolicitudAprobacionRespuesta:
    entradas_raw = [
        ("licencia", licencia),
        ("soat", soat),
        ("tarjeta_propiedad", tarjeta_propiedad),
        ("antecedentes", antecedentes),
        ("foto", foto),
    ]
    archivos: list[ArchivoCertificadoEntrada] = []
    for tipo, archivo in entradas_raw:
        archivos.append(
            ArchivoCertificadoEntrada(
                tipo=tipo,
                nombre_archivo=archivo.filename or f"{tipo}.bin",
                tipo_contenido=archivo.content_type or "application/octet-stream",
                contenido=await archivo.read(),
            )
        )

    caso_uso = EnviarSolicitudConductorParticular(
        repo_usuarios=contenedor.repo_usuarios,
        repo_solicitudes=contenedor.repo_solicitudes,
        almacenamiento_archivos=contenedor.almacenamiento_archivos,
    )
    solicitud = await caso_uso.ejecutar(usuario_id=datos_token.usuario_id, archivos=archivos)
    return mapear_solicitud(solicitud)


@router.get(
    "/mi-perfil",
    response_model=UsuarioRespuesta,
    summary="Consultar el perfil del usuario autenticado",
)
async def obtener_mi_perfil(
    datos_token: DatosTokenJWT = Depends(obtener_token_actual),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> UsuarioRespuesta:
    usuario = await contenedor.repo_usuarios.buscar_por_id(datos_token.usuario_id)
    if usuario is None:
        raise ErrorNoEncontrado("Perfil de usuario no encontrado.", codigo="USUARIO_NO_ENCONTRADO")
    return mapear_usuario(usuario)


@router.post(
    "/refrescar",
    response_model=TokensRespuesta,
    summary="Refrescar tokens JWT",
)
async def refrescar_tokens(
    peticion: RefrescarTokenPeticion,
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> TokensRespuesta:
    caso_uso = RefrescarSesion(
        repo_usuarios=contenedor.repo_usuarios,
        almacen_sesiones=contenedor.almacen_otp_sesiones,
        gestor_jwt=contenedor.gestor_jwt,
    )
    tokens = await caso_uso.ejecutar(peticion.token_refresco)
    return mapear_tokens(tokens)


@router.post(
    "/cerrar-sesion",
    response_model=MensajeRespuesta,
    summary="Cerrar sesión y revocar token actual en Redis",
)
async def cerrar_sesion(
    datos_token: DatosTokenJWT = Depends(obtener_token_actual),
    contenedor: ContenedorCore = Depends(obtener_contenedor),
) -> MensajeRespuesta:
    caso_uso = CerrarSesion(almacen_sesiones=contenedor.almacen_otp_sesiones)
    await caso_uso.ejecutar(datos_token)
    return MensajeRespuesta(mensaje="Sesión cerrada y token revocado correctamente.")
