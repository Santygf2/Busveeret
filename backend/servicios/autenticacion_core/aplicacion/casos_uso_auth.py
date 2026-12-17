"""Casos de uso de autenticación multi-rol, OTP, OAuth, alternancia de perfil y Conductor de Bus."""

from dataclasses import dataclass
from datetime import UTC, datetime
import secrets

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
    DatosTokenJWT,
    GestorJWT,
    ParTokensJWT,
    generar_hash_contrasena,
    verificar_contrasena,
)
from servicios.autenticacion_core.dominio.entidades import Usuario
from servicios.autenticacion_core.dominio.puertos import (
    PuertoAlmacenamientoOTPYSesiones,
    PuertoNotificadorOTP,
    PuertoProveedorOAuth,
    PuertoRepositorioConductoresBus,
    PuertoRepositorioEmpresas,
    PuertoRepositorioUsuarios,
)


def normalizar_correo(correo: str) -> str:
    """Normaliza correos electrónicos para garantizar unicidad insensible a mayúsculas."""
    return correo.strip().lower()


def validar_contrasena_segura(contrasena: str) -> None:
    """Valida requisitos mínimos de fortaleza de contraseña."""
    if len(contrasena) < 8:
        raise ErrorValidacion(
            "La contraseña debe tener al menos 8 caracteres.",
            codigo="CONTRASENA_DEBIL",
        )


@dataclass(frozen=True)
class ResultadoSesionUsuario:
    """Resultado estándar de autenticación con datos de usuario y par de tokens JWT."""

    usuario: Usuario
    tokens: ParTokensJWT


@dataclass(frozen=True)
class ResultadoSesionConductorBus:
    """Resultado de autenticación simplificada de Conductor de Bus."""

    conductor_id: str
    nombre: str
    cedula: str
    empresa_id: str
    codigo_empresa: str
    tokens: ParTokensJWT


class SolicitarCodigoOTP:
    """Genera un código OTP numérico, lo almacena en Redis con TTL y lo envía al correo."""

    def __init__(
        self,
        almacen_otp: PuertoAlmacenamientoOTPYSesiones,
        notificador_otp: PuertoNotificadorOTP,
        configuracion: Configuracion,
    ) -> None:
        self._almacen_otp = almacen_otp
        self._notificador_otp = notificador_otp
        self._configuracion = configuracion

    async def ejecutar(self, correo: str) -> int:
        correo_limpio = normalizar_correo(correo)
        longitud = self._configuracion.otp_longitud
        codigo = "".join(secrets.choice("0123456789") for _ in range(longitud))
        ttl = self._configuracion.otp_ttl_segundos

        await self._almacen_otp.guardar_otp(correo_limpio, codigo, ttl)
        await self._notificador_otp.enviar_codigo_otp(correo_limpio, codigo, ttl)
        return ttl


class RegistrarUsuarioGeneral:
    """Registra una cuenta de usuario general (perfil base Pasajero) con correo, contraseña y OTP."""

    def __init__(
        self,
        repo_usuarios: PuertoRepositorioUsuarios,
        almacen_otp: PuertoAlmacenamientoOTPYSesiones,
        gestor_jwt: GestorJWT,
    ) -> None:
        self._repo_usuarios = repo_usuarios
        self._almacen_otp = almacen_otp
        self._gestor_jwt = gestor_jwt

    async def ejecutar(
        self,
        correo: str,
        contrasena: str,
        nombre_completo: str,
        codigo_otp: str,
    ) -> ResultadoSesionUsuario:
        correo_limpio = normalizar_correo(correo)
        validar_contrasena_segura(contrasena)

        existente = await self._repo_usuarios.buscar_por_correo(correo_limpio)
        if existente is not None:
            raise ErrorConflicto(
                "Ya existe una cuenta registrada con este correo electrónico.",
                codigo="CORREO_DUPLICADO",
            )

        otp_valido = await self._almacen_otp.verificar_y_consumir_otp(correo_limpio, codigo_otp.strip())
        if not otp_valido:
            raise ErrorAutenticacion(
                "El código OTP es inválido o ha expirado.",
                codigo="OTP_INVALIDO",
            )

        usuario = Usuario(
            correo=correo_limpio,
            nombre_completo=nombre_completo.strip(),
            hash_contrasena=generar_hash_contrasena(contrasena),
            roles_habilitados=[RolUsuario.PASAJERO],
            rol_activo=RolUsuario.PASAJERO,
        )
        usuario = await self._repo_usuarios.crear(usuario)

        tokens = self._gestor_jwt.emitir_par_tokens(
            usuario_id=usuario.id,
            roles_habilitados=[r.value for r in usuario.roles_habilitados],
            rol_activo=usuario.rol_activo.value,
            empresa_id=usuario.empresa_id,
        )
        return ResultadoSesionUsuario(usuario=usuario, tokens=tokens)


class IniciarSesionCorreo:
    """Autentica usuarios generales, administradores de empresa y SuperAdmin con correo y contraseña."""

    def __init__(
        self,
        repo_usuarios: PuertoRepositorioUsuarios,
        repo_empresas: PuertoRepositorioEmpresas,
        almacen_otp: PuertoAlmacenamientoOTPYSesiones,
        gestor_jwt: GestorJWT,
    ) -> None:
        self._repo_usuarios = repo_usuarios
        self._repo_empresas = repo_empresas
        self._almacen_otp = almacen_otp
        self._gestor_jwt = gestor_jwt

    async def ejecutar(
        self,
        correo: str,
        contrasena: str,
        codigo_otp: str | None = None,
    ) -> ResultadoSesionUsuario:
        correo_limpio = normalizar_correo(correo)
        usuario = await self._repo_usuarios.buscar_por_correo(correo_limpio)
        if usuario is None or not usuario.hash_contrasena:
            raise ErrorAutenticacion(
                "Correo o contraseña incorrectos.",
                codigo="CREDENCIALES_INVALIDAS",
            )

        if not usuario.activo:
            raise ErrorAutorizacion(
                "La cuenta se encuentra deshabilitada.",
                codigo="CUENTA_INACTIVA",
            )

        if not verificar_contrasena(contrasena, usuario.hash_contrasena):
            raise ErrorAutenticacion(
                "Correo o contraseña incorrectos.",
                codigo="CREDENCIALES_INVALIDAS",
            )

        # Para cuentas corporativas de Empresa de Bus, se valida OTP si se requiere doble factor
        if RolUsuario.ADMIN_EMPRESA in usuario.roles_habilitados:
            if not codigo_otp:
                raise ErrorAutenticacion(
                    "Las cuentas administrativas de empresa requieren código OTP válido.",
                    codigo="OTP_REQUERIDO_EMPRESA",
                )
            otp_valido = await self._almacen_otp.verificar_y_consumir_otp(
                correo_limpio,
                codigo_otp.strip(),
            )
            if not otp_valido:
                raise ErrorAutenticacion(
                    "El código OTP corporativo es inválido o ha expirado.",
                    codigo="OTP_INVALIDO",
                )

            if usuario.empresa_id:
                empresa = await self._repo_empresas.buscar_por_id(usuario.empresa_id)
                if empresa is not None and empresa.estado_suscripcion == EstadoSuscripcionEmpresa.SUSPENDIDA:
                    raise ErrorAutorizacion(
                        "La empresa se encuentra suspendida por SuperAdmin. "
                        f"Motivo: {empresa.motivo_suspension or 'No especificado'}.",
                        codigo="EMPRESA_SUSPENDIDA",
                    )
        elif codigo_otp is not None:
            otp_valido = await self._almacen_otp.verificar_y_consumir_otp(
                correo_limpio,
                codigo_otp.strip(),
            )
            if not otp_valido:
                raise ErrorAutenticacion(
                    "El código OTP es inválido o ha expirado.",
                    codigo="OTP_INVALIDO",
                )

        tokens = self._gestor_jwt.emitir_par_tokens(
            usuario_id=usuario.id,
            roles_habilitados=[r.value for r in usuario.roles_habilitados],
            rol_activo=usuario.rol_activo.value,
            empresa_id=usuario.empresa_id,
        )
        return ResultadoSesionUsuario(usuario=usuario, tokens=tokens)


class IniciarSesionOAuth:
    """Crea o vincula una cuenta usando un token válido de Google o Apple."""

    def __init__(
        self,
        repo_usuarios: PuertoRepositorioUsuarios,
        repo_empresas: PuertoRepositorioEmpresas,
        proveedor_oauth: PuertoProveedorOAuth,
        gestor_jwt: GestorJWT,
    ) -> None:
        self._repo_usuarios = repo_usuarios
        self._repo_empresas = repo_empresas
        self._proveedor_oauth = proveedor_oauth
        self._gestor_jwt = gestor_jwt

    async def ejecutar(self, proveedor: str, token_id: str) -> ResultadoSesionUsuario:
        proveedor_limpio = proveedor.strip().lower()
        if proveedor_limpio not in ("google", "apple"):
            raise ErrorValidacion(
                "Proveedor OAuth no soportado. Use 'google' o 'apple'.",
                codigo="PROVEEDOR_OAUTH_INVALIDO",
            )

        datos_oauth = await self._proveedor_oauth.verificar_token_id(proveedor_limpio, token_id)
        correo_limpio = normalizar_correo(datos_oauth.correo)

        usuario = await self._repo_usuarios.buscar_por_oauth(
            proveedor_limpio,
            datos_oauth.proveedor_usuario_id,
        )
        if usuario is None:
            usuario = await self._repo_usuarios.buscar_por_correo(correo_limpio)
            if usuario is not None:
                usuario.oauth_proveedores[proveedor_limpio] = datos_oauth.proveedor_usuario_id
                usuario = await self._repo_usuarios.actualizar(usuario)
            else:
                usuario = Usuario(
                    correo=correo_limpio,
                    nombre_completo=datos_oauth.nombre_completo,
                    hash_contrasena=None,
                    roles_habilitados=[RolUsuario.PASAJERO],
                    rol_activo=RolUsuario.PASAJERO,
                    oauth_proveedores={proveedor_limpio: datos_oauth.proveedor_usuario_id},
                )
                usuario = await self._repo_usuarios.crear(usuario)

        if not usuario.activo:
            raise ErrorAutorizacion("La cuenta se encuentra deshabilitada.", codigo="CUENTA_INACTIVA")

        if usuario.empresa_id and RolUsuario.ADMIN_EMPRESA in usuario.roles_habilitados:
            empresa = await self._repo_empresas.buscar_por_id(usuario.empresa_id)
            if empresa is not None and empresa.estado_suscripcion == EstadoSuscripcionEmpresa.SUSPENDIDA:
                raise ErrorAutorizacion(
                    "La empresa se encuentra suspendida por SuperAdmin.",
                    codigo="EMPRESA_SUSPENDIDA",
                )

        tokens = self._gestor_jwt.emitir_par_tokens(
            usuario_id=usuario.id,
            roles_habilitados=[r.value for r in usuario.roles_habilitados],
            rol_activo=usuario.rol_activo.value,
            empresa_id=usuario.empresa_id,
        )
        return ResultadoSesionUsuario(usuario=usuario, tokens=tokens)


class AlternarPerfilUsuario:
    """Alterna el perfil activo entre Pasajero y Conductor Particular sin cerrar sesión."""

    def __init__(
        self,
        repo_usuarios: PuertoRepositorioUsuarios,
        gestor_jwt: GestorJWT,
    ) -> None:
        self._repo_usuarios = repo_usuarios
        self._gestor_jwt = gestor_jwt

    async def ejecutar(self, usuario_id: str, rol_destino: RolUsuario) -> ResultadoSesionUsuario:
        usuario = await self._repo_usuarios.buscar_por_id(usuario_id)
        if usuario is None:
            raise ErrorNoEncontrado("Usuario no encontrado.", codigo="USUARIO_NO_ENCONTRADO")

        usuario.alternar_rol_activo(rol_destino)
        usuario = await self._repo_usuarios.actualizar(usuario)

        tokens = self._gestor_jwt.emitir_par_tokens(
            usuario_id=usuario.id,
            roles_habilitados=[r.value for r in usuario.roles_habilitados],
            rol_activo=usuario.rol_activo.value,
            empresa_id=usuario.empresa_id,
        )
        return ResultadoSesionUsuario(usuario=usuario, tokens=tokens)


class AutenticarConductorBus:
    """Autentica un Conductor de Bus únicamente con su cédula y el código único de empresa."""

    def __init__(
        self,
        repo_empresas: PuertoRepositorioEmpresas,
        repo_conductores_bus: PuertoRepositorioConductoresBus,
        gestor_jwt: GestorJWT,
    ) -> None:
        self._repo_empresas = repo_empresas
        self._repo_conductores_bus = repo_conductores_bus
        self._gestor_jwt = gestor_jwt

    async def ejecutar(self, cedula: str, codigo_empresa: str) -> ResultadoSesionConductorBus:
        cedula_limpia = cedula.strip()
        codigo_limpio = codigo_empresa.strip().upper()

        if not cedula_limpia or not codigo_limpio:
            raise ErrorValidacion(
                "La cédula y el código único de empresa son obligatorios.",
                codigo="DATOS_CONDUCTOR_BUS_REQUERIDOS",
            )

        empresa = await self._repo_empresas.buscar_por_codigo(codigo_limpio)
        if empresa is None:
            raise ErrorAutorizacion(
                "El código de empresa no existe o es inválido.",
                codigo="CODIGO_EMPRESA_INVALIDO",
            )

        if not empresa.tiene_suscripcion_operativa():
            raise ErrorAutorizacion(
                "La empresa no tiene una suscripción activa en Wompi o se encuentra suspendida.",
                codigo="SUSCRIPCION_EMPRESA_INACTIVA",
            )

        conductor = await self._repo_conductores_bus.buscar_por_empresa_y_cedula(
            empresa.id,
            cedula_limpia,
        )
        if conductor is None or not conductor.activo:
            raise ErrorAutorizacion(
                "No se encontró un conductor activo con esa cédula en la empresa indicada.",
                codigo="CONDUCTOR_BUS_NO_AUTORIZADO",
            )

        tokens = self._gestor_jwt.emitir_par_tokens(
            usuario_id=conductor.id,
            roles_habilitados=[RolUsuario.CONDUCTOR_BUS.value],
            rol_activo=RolUsuario.CONDUCTOR_BUS.value,
            empresa_id=empresa.id,
        )
        return ResultadoSesionConductorBus(
            conductor_id=conductor.id,
            nombre=conductor.nombre,
            cedula=conductor.cedula,
            empresa_id=empresa.id,
            codigo_empresa=empresa.codigo_empresa,
            tokens=tokens,
        )


class RefrescarSesion:
    """Emite un nuevo par de tokens a partir de un token de refresco válido y no revocado."""

    def __init__(
        self,
        repo_usuarios: PuertoRepositorioUsuarios,
        almacen_sesiones: PuertoAlmacenamientoOTPYSesiones,
        gestor_jwt: GestorJWT,
    ) -> None:
        self._repo_usuarios = repo_usuarios
        self._almacen_sesiones = almacen_sesiones
        self._gestor_jwt = gestor_jwt

    async def ejecutar(self, token_refresco: str) -> ParTokensJWT:
        datos = self._gestor_jwt.decodificar_token(token_refresco, tipo_esperado="refresco")
        if await self._almacen_sesiones.esta_token_revocado(datos.jti):
            raise ErrorAutenticacion(
                "El token de refresco fue revocado.",
                codigo="TOKEN_REVOCADO",
            )

        if datos.rol_activo == RolUsuario.CONDUCTOR_BUS.value:
            return self._gestor_jwt.emitir_par_tokens(
                usuario_id=datos.usuario_id,
                roles_habilitados=datos.roles_habilitados,
                rol_activo=datos.rol_activo,
                empresa_id=datos.empresa_id,
            )

        usuario = await self._repo_usuarios.buscar_por_id(datos.usuario_id)
        if usuario is None or not usuario.activo:
            raise ErrorAutenticacion("La cuenta ya no está disponible.", codigo="CUENTA_INACTIVA")

        return self._gestor_jwt.emitir_par_tokens(
            usuario_id=usuario.id,
            roles_habilitados=[r.value for r in usuario.roles_habilitados],
            rol_activo=usuario.rol_activo.value,
            empresa_id=usuario.empresa_id,
        )


class CerrarSesion:
    """Revoca el token JWT actual en Redis hasta su expiración natural."""

    def __init__(self, almacen_sesiones: PuertoAlmacenamientoOTPYSesiones) -> None:
        self._almacen_sesiones = almacen_sesiones

    async def ejecutar(self, datos_token: DatosTokenJWT) -> None:
        ahora_ts = int(datetime.now(UTC).timestamp())
        ttl_restante = max(1, datos_token.exp - ahora_ts)
        await self._almacen_sesiones.revocar_token(datos_token.jti, ttl_restante)
