"""Entrega el código de autenticación por correo mediante SMTP con TLS."""

import asyncio
from email.errors import HeaderParseError
from email.headerregistry import Address
from email.message import EmailMessage
import smtplib
import ssl

from compartido.configuracion import Configuracion
from compartido.dominio.excepciones import ErrorIntegracionExterna
from servicios.autenticacion_core.dominio.puertos import PuertoNotificadorOTP


class NotificadorOTPSMTP(PuertoNotificadorOTP):
    def __init__(self, configuracion: Configuracion) -> None:
        self._configuracion = configuracion

    async def enviar_codigo_otp(
        self, destino_correo: str, codigo: str, ttl_segundos: int
    ) -> None:
        cfg = self._configuracion
        if errores_smtp(cfg):
            raise ErrorIntegracionExterna(
                "El envío de correo aún no está configurado.", codigo="OTP_SMTP_NO_CONFIGURADO"
            )

        mensaje = EmailMessage()
        mensaje["From"] = Address(cfg.smtp_nombre_remitente, addr_spec=cfg.smtp_remitente)
        mensaje["To"] = destino_correo
        mensaje["Subject"] = "Código de verificación de Busveeret"
        mensaje.set_content(
            f"Tu código de verificación es {codigo}. Vence en {ttl_segundos} segundos.\n"
            "Si no solicitaste este código, puedes ignorar este correo."
        )
        try:
            await asyncio.to_thread(self._entregar, mensaje)
        except (OSError, smtplib.SMTPException):
            raise ErrorIntegracionExterna(
                "No fue posible enviar el código por correo. Inténtalo de nuevo.",
                codigo="OTP_ENVIO_FALLIDO",
            ) from None

    def _entregar(self, mensaje: EmailMessage) -> None:
        cfg = self._configuracion
        tls = ssl.create_default_context()
        if cfg.smtp_seguridad == "tls":
            conexion = smtplib.SMTP_SSL(
                cfg.smtp_host, cfg.smtp_puerto, timeout=cfg.smtp_timeout_segundos, context=tls
            )
        else:
            conexion = smtplib.SMTP(
                cfg.smtp_host, cfg.smtp_puerto, timeout=cfg.smtp_timeout_segundos
            )
        with conexion:
            if cfg.smtp_seguridad == "starttls":
                conexion.starttls(context=tls)
            if cfg.smtp_usuario:
                conexion.login(cfg.smtp_usuario, cfg.smtp_contrasena)
            conexion.send_message(mensaje)


def errores_smtp(cfg: Configuracion) -> list[str]:
    faltantes = [
        nombre for nombre, valor in (
            ("SMTP_HOST", cfg.smtp_host), ("SMTP_REMITENTE", cfg.smtp_remitente)
        ) if not valor.strip()
    ]
    if bool(cfg.smtp_usuario) != bool(cfg.smtp_contrasena):
        faltantes.append("SMTP_CONTRASENA" if cfg.smtp_usuario else "SMTP_USUARIO")
    try:
        Address(cfg.smtp_nombre_remitente, addr_spec=cfg.smtp_remitente)
    except (ValueError, IndexError, HeaderParseError):
        if "SMTP_REMITENTE" not in faltantes:
            faltantes.append("SMTP_REMITENTE / SMTP_NOMBRE_REMITENTE")
    return faltantes
