"""Adaptador OAuth para verificación de tokens de Google y Apple."""

import httpx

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

        if proveedor == "google":
            return await self._verificar_google_real(token_id)

        raise ErrorIntegracionExterna(
            "La verificación OAuth productiva para Apple requiere configurar JWKS de Apple.",
            codigo="OAUTH_APPLE_NO_CONFIGURADO",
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

    async def _verificar_google_real(self, token_id: str) -> DatosUsuarioOAuth:
        url = "https://oauth2.googleapis.com/tokeninfo"
        async with httpx.AsyncClient(timeout=10.0) as cliente:
            respuesta = await cliente.get(url, params={"id_token": token_id})

        if respuesta.status_code != 200:
            raise ErrorAutenticacion(
                "Token ID de Google inválido o expirado.",
                codigo="TOKEN_OAUTH_INVALIDO",
            )

        datos = respuesta.json()
        aud = datos.get("aud")
        if self._configuracion.oauth_google_client_id and aud != self._configuracion.oauth_google_client_id:
            raise ErrorAutenticacion(
                "El token de Google no corresponde a esta aplicación.",
                codigo="OAUTH_AUDIENCIA_INVALIDA",
            )

        return DatosUsuarioOAuth(
            proveedor="google",
            proveedor_usuario_id=str(datos["sub"]),
            correo=str(datos["email"]).strip().lower(),
            nombre_completo=str(datos.get("name", datos["email"])),
        )
