"""Adaptador OAuth para verificación de tokens de Google y Apple."""

from functools import lru_cache

from anyio import to_thread
import jwt

from compartido.configuracion import Configuracion
from compartido.dominio.excepciones import ErrorAutenticacion, ErrorIntegracionExterna
from servicios.autenticacion_core.dominio.puertos import (
    DatosUsuarioOAuth,
    PuertoProveedorOAuth,
)


class AdaptadorProveedorOAuth(PuertoProveedorOAuth):
    """Valida tokens OAuth de Google y Apple (con soporte de modo sandbox para desarrollo/pruebas)."""

    def __init__(self, configuracion: Configuracion) -> None:
        self._configuracion = configuracion

    async def verificar_token_id(self, proveedor: str, token_id: str) -> DatosUsuarioOAuth:
        if self._configuracion.oauth_modo_pruebas:
            return self._verificar_token_sandbox(proveedor, token_id)

        proveedores = {
            "google": (
                self._configuracion.oauth_google_client_id,
                ("https://accounts.google.com", "accounts.google.com"),
                "https://www.googleapis.com/oauth2/v3/certs",
            ),
            "apple": (
                self._configuracion.oauth_apple_client_id,
                ("https://appleid.apple.com",),
                "https://appleid.apple.com/auth/keys",
            ),
        }
        if proveedor not in proveedores:
            raise ErrorAutenticacion("Proveedor OAuth no válido.", codigo="TOKEN_OAUTH_INVALIDO")
        audiencia, emisores, url_claves = proveedores[proveedor]
        if not audiencia:
            raise ErrorIntegracionExterna(
                "El proveedor OAuth no tiene un identificador de cliente configurado.",
                codigo="OAUTH_PROVEEDOR_NO_CONFIGURADO",
            )
        try:
            datos = await to_thread.run_sync(
                self._validar_firma, token_id, audiencia, emisores, url_claves
            )
        except jwt.PyJWKClientConnectionError:
            raise ErrorIntegracionExterna(
                "El proveedor OAuth no está disponible temporalmente.",
                codigo="OAUTH_PROVEEDOR_NO_DISPONIBLE",
            ) from None
        except jwt.InvalidAudienceError:
            raise ErrorAutenticacion(
                "El token OAuth no corresponde a esta aplicación.",
                codigo="OAUTH_AUDIENCIA_INVALIDA",
            ) from None
        except jwt.PyJWTError:
            raise ErrorAutenticacion(
                "Token OAuth inválido o expirado.", codigo="TOKEN_OAUTH_INVALIDO"
            ) from None

        correo = datos.get("email")
        if not isinstance(correo, str) or not correo.strip() or datos.get("email_verified") not in (True, "true"):
            raise ErrorAutenticacion(
                "El proveedor OAuth no confirmó el correo.", codigo="OAUTH_CORREO_NO_VERIFICADO"
            )
        return DatosUsuarioOAuth(
            proveedor=proveedor,
            proveedor_usuario_id=datos["sub"],
            correo=correo.strip().lower(),
            nombre_completo=str(datos.get("name") or correo),
        )

    @staticmethod
    def _validar_firma(
        token_id: str, audiencia: str, emisores: tuple[str, ...], url_claves: str
    ) -> dict:
        if jwt.get_unverified_header(token_id).get("alg") != "RS256":
            raise jwt.InvalidAlgorithmError()
        clave = _cliente_claves(url_claves).get_signing_key_from_jwt(token_id)
        return jwt.decode(
            token_id,
            clave.key,
            algorithms=["RS256"],
            audience=audiencia,
            issuer=emisores,
            options={"require": ["iss", "aud", "exp", "iat", "sub"]},
        )

    @staticmethod
    def _verificar_token_sandbox(proveedor: str, token_id: str) -> DatosUsuarioOAuth:
        """Formato sandbox: `<proveedor>:<sub_id>:<correo>:<nombre>`."""
        partes = token_id.split(":")
        if len(partes) < 4 or partes[0].strip().lower() != proveedor:
            raise ErrorAutenticacion(
                "Token OAuth inválido o mal formado.",
                codigo="TOKEN_OAUTH_INVALIDO",
            )
        return DatosUsuarioOAuth(
            proveedor=proveedor,
            proveedor_usuario_id=partes[1].strip(),
            correo=partes[2].strip().lower(),
            nombre_completo=":".join(partes[3:]).strip(),
        )


@lru_cache(maxsize=2)
def _cliente_claves(url: str) -> jwt.PyJWKClient:
    return jwt.PyJWKClient(url, timeout=5)
