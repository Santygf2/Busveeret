from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
from unittest.mock import AsyncMock, MagicMock, patch
import asyncio

import fakeredis.aioredis
import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa

from compartido.configuracion import Configuracion
from compartido.dominio.excepciones import ErrorAutenticacion, ErrorConflicto, ErrorIntegracionExterna
from compartido.infraestructura.arranque import validar_entorno
from servicios.autenticacion_core.infraestructura.adaptador_oauth import AdaptadorProveedorOAuth
from servicios.autenticacion_core.infraestructura.adaptador_redis import AdaptadorRedisOTPYSesiones
from servicios.autenticacion_core.infraestructura.notificador_smtp import NotificadorOTPSMTP, errores_smtp


async def test_smtp_usa_starttls_y_permite_relay():
    cfg = Configuracion(smtp_host="correo", smtp_remitente="otp@example.org", smtp_usuario="", smtp_contrasena="")
    conexion = MagicMock()
    conexion.__enter__.return_value = conexion
    with patch("smtplib.SMTP", return_value=conexion):
        await NotificadorOTPSMTP(cfg).enviar_codigo_otp("piloto@example.org", "123456", 60)
    conexion.starttls.assert_called_once()
    conexion.login.assert_not_called()
    assert "123456" in conexion.send_message.call_args.args[0].get_content()
    assert errores_smtp(cfg.model_copy(update={"smtp_usuario": "cuenta"})) == ["SMTP_CONTRASENA"]


async def test_fallo_de_entrega_permite_reintentar_y_otp_es_atomico():
    async with fakeredis.aioredis.FakeRedis(decode_responses=True) as redis:
        almacen = AdaptadorRedisOTPYSesiones(redis, reenvio=30, intentos=2)
        correo = "piloto@example.org"
        notificador = SimpleNamespace(enviar_codigo_otp=AsyncMock(side_effect=ErrorIntegracionExterna("Prueba")))
        with pytest.raises(ErrorIntegracionExterna):
            await almacen.emitir_otp(correo, "123456", 60, notificador)
        assert not await almacen.verificar_y_consumir_otp(correo, "123456")
        notificador.enviar_codigo_otp.side_effect = None
        await almacen.emitir_otp(correo, "654321", 60, notificador)
        with pytest.raises(ErrorConflicto, match="Espera"):
            await almacen.emitir_otp(correo, "111111", 60, notificador)
        resultados = await asyncio.gather(
            *(almacen.verificar_y_consumir_otp(correo, "654321") for _ in range(2))
        )
        assert sorted(resultados) == [False, True]
        await almacen.guardar_otp(correo, "654321", 60)
        for _ in range(2):
            assert not await almacen.verificar_y_consumir_otp(correo, "111111")
        assert not await almacen.verificar_y_consumir_otp(correo, "654321")


async def test_google_verifica_firma_audiencia_emisor_expiracion_y_correo():
    cfg = Configuracion(oauth_modo_pruebas=False, oauth_google_client_id="piloto")
    adaptador = AdaptadorProveedorOAuth(cfg)
    clave = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    jwks = SimpleNamespace(get_signing_key_from_jwt=lambda _: SimpleNamespace(key=clave.public_key()))
    ahora = datetime.now(timezone.utc)
    datos = dict(sub="piloto", aud="piloto", iss="https://accounts.google.com", iat=ahora,
                 exp=ahora + timedelta(minutes=2), email="piloto@example.org", email_verified=True)
    with patch("servicios.autenticacion_core.infraestructura.adaptador_oauth._cliente_claves", return_value=jwks):
        token = jwt.encode(datos, clave, algorithm="RS256")
        assert (await adaptador.verificar_token_id("google", token)).correo == datos["email"]
        for cambio in ({"aud": "distinto"}, {"iss": "https://example.org"},
                       {"exp": ahora - timedelta(seconds=1)}, {"email_verified": False}):
            with pytest.raises(ErrorAutenticacion):
                await adaptador.verificar_token_id("google", jwt.encode(datos | cambio, clave, algorithm="RS256"))


def test_produccion_rechaza_modos_de_pruebas():
    cfg = Configuracion(entorno="produccion", modo_memoria=True, oauth_modo_pruebas=True, otp_modo_entrega="local")
    with pytest.raises(RuntimeError, match="MODO_MEMORIA.*OAUTH_MODO_PRUEBAS.*OTP_MODO_ENTREGA"):
        validar_entorno(cfg, "autenticacion_core")
