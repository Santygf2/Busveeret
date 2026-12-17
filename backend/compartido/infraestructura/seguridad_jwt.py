"""Utilidades de seguridad: hash de contraseñas con scrypt y tokens JWT multi-rol."""

from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
import hashlib
import hmac
import secrets
from typing import Any
import uuid

import jwt

from compartido.configuracion import Configuracion
from compartido.dominio.excepciones import ErrorAutenticacion


def generar_hash_contrasena(contrasena_plana: str) -> str:
    """Genera un hash seguro usando scrypt (RFC 7914) con sal aleatoria."""
    sal = secrets.token_bytes(16)
    derivada = hashlib.scrypt(
        contrasena_plana.encode("utf-8"),
        salt=sal,
        n=2**14,
        r=8,
        p=1,
        dklen=32,
    )
    return f"scrypt${sal.hex()}${derivada.hex()}"


def verificar_contrasena(contrasena_plana: str, hash_almacenado: str) -> bool:
    """Verifica en tiempo constante si la contraseña coincide con el hash almacenado."""
    try:
        algoritmo, sal_hex, hash_hex = hash_almacenado.split("$")
        if algoritmo != "scrypt":
            return False
        sal = bytes.fromhex(sal_hex)
        esperado = bytes.fromhex(hash_hex)
    except ValueError:
        return False

    calculado = hashlib.scrypt(
        contrasena_plana.encode("utf-8"),
        salt=sal,
        n=2**14,
        r=8,
        p=1,
        dklen=len(esperado),
    )
    return hmac.compare_digest(calculado, esperado)


@dataclass(frozen=True)
class ParTokensJWT:
    """Par de tokens JWT emitidos al autenticar o alternar perfil."""

    token_acceso: str
    token_refresco: str
    tipo_token: str = "bearer"
    expira_en_segundos: int = 3600


@dataclass(frozen=True)
class DatosTokenJWT:
    """Claims decodificados y validados de un token JWT de Busveeret."""

    usuario_id: str
    roles_habilitados: list[str]
    rol_activo: str
    empresa_id: str | None
    tipo: str
    jti: str
    exp: int


class GestorJWT:
    """Emisor y verificador de tokens JWT multi-rol para Busveeret."""

    def __init__(self, configuracion: Configuracion) -> None:
        self._secreto = configuracion.jwt_secreto
        self._algoritmo = configuracion.jwt_algoritmo
        self._minutos_acceso = configuracion.jwt_minutos_acceso
        self._dias_refresco = configuracion.jwt_dias_refresco

    def emitir_par_tokens(
        self,
        usuario_id: str,
        roles_habilitados: list[str],
        rol_activo: str,
        empresa_id: str | None = None,
    ) -> ParTokensJWT:
        """Emite un token de acceso y un token de refresco con claims de rol y empresa."""
        ahora = datetime.now(UTC)
        exp_acceso = ahora + timedelta(minutes=self._minutos_acceso)
        exp_refresco = ahora + timedelta(days=self._dias_refresco)

        carga_base: dict[str, Any] = {
            "sub": usuario_id,
            "roles_habilitados": roles_habilitados,
            "rol_activo": rol_activo,
            "iat": int(ahora.timestamp()),
        }
        if empresa_id:
            carga_base["empresa_id"] = empresa_id

        carga_acceso = {
            **carga_base,
            "tipo": "acceso",
            "jti": str(uuid.uuid4()),
            "exp": int(exp_acceso.timestamp()),
        }
        carga_refresco = {
            **carga_base,
            "tipo": "refresco",
            "jti": str(uuid.uuid4()),
            "exp": int(exp_refresco.timestamp()),
        }

        token_acceso = jwt.encode(carga_acceso, self._secreto, algorithm=self._algoritmo)
        token_refresco = jwt.encode(carga_refresco, self._secreto, algorithm=self._algoritmo)

        return ParTokensJWT(
            token_acceso=token_acceso,
            token_refresco=token_refresco,
            expira_en_segundos=self._minutos_acceso * 60,
        )

    def decodificar_token(self, token: str, tipo_esperado: str = "acceso") -> DatosTokenJWT:
        """Valida firma, vigencia y tipo de un token JWT."""
        try:
            payload = jwt.decode(token, self._secreto, algorithms=[self._algoritmo])
        except jwt.ExpiredSignatureError as exc:
            raise ErrorAutenticacion("El token ha expirado.", codigo="TOKEN_EXPIRADO") from exc
        except jwt.InvalidTokenError as exc:
            raise ErrorAutenticacion("El token de autenticación es inválido.", codigo="TOKEN_INVALIDO") from exc

        tipo = payload.get("tipo")
        if tipo != tipo_esperado:
            raise ErrorAutenticacion(
                f"Se esperaba un token de tipo '{tipo_esperado}'.",
                codigo="TIPO_TOKEN_INVALIDO",
            )

        return DatosTokenJWT(
            usuario_id=str(payload["sub"]),
            roles_habilitados=list(payload.get("roles_habilitados", [])),
            rol_activo=str(payload["rol_activo"]),
            empresa_id=payload.get("empresa_id"),
            tipo=tipo,
            jti=str(payload["jti"]),
            exp=int(payload["exp"]),
        )
