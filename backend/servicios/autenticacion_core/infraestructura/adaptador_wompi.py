"""Adaptador de pasarela de pagos Wompi (Colombia, COP) y validación criptográfica de webhooks."""

import hashlib
import hmac
from typing import Any
from urllib.parse import quote, urlencode

import httpx

from compartido.configuracion import Configuracion
from compartido.dominio.excepciones import ErrorIntegracionExterna
from servicios.autenticacion_core.dominio.puertos import (
    DatosCheckoutWompi,
    PuertoPasarelaPago,
)


def obtener_valor_anidado(diccionario: dict[str, Any], ruta_propiedad: str) -> Any:
    """Resuelve una ruta con puntos (ej. 'transaction.id') dentro de `payload['data']`."""
    actual: Any = diccionario
    for segmento in ruta_propiedad.split("."):
        if not isinstance(actual, dict) or segmento not in actual:
            return None
        actual = actual[segmento]
    return actual


def calcular_checksum_evento_wompi(payload: dict[str, Any], secreto_eventos: str) -> str | None:
    """Calcula el checksum SHA-256 oficial de eventos webhook de Wompi Colombia."""
    firma = payload.get("signature")
    datos = payload.get("data")
    timestamp = payload.get("timestamp")

    if not isinstance(firma, dict) or not isinstance(datos, dict) or timestamp is None:
        return None

    propiedades = firma.get("properties")
    if not isinstance(propiedades, list) or not propiedades:
        return None

    valores: list[str] = []
    for prop in propiedades:
        valor = obtener_valor_anidado(datos, str(prop))
        if valor is None:
            return None
        valores.append(str(valor))

    cadena = "".join(valores) + str(timestamp) + secreto_eventos
    return hashlib.sha256(cadena.encode("utf-8")).hexdigest()


class AdaptadorPasarelaWompi(PuertoPasarelaPago):
    """Implementación de `PuertoPasarelaPago` para Wompi Colombia (Sandbox y Producción)."""

    def __init__(self, configuracion: Configuracion) -> None:
        self._configuracion = configuracion

    async def crear_transaccion_checkout(
        self,
        referencia_pago: str,
        monto_cop: int,
        correo_cliente: str,
    ) -> DatosCheckoutWompi:
        if not self._configuracion.wompi_habilitado:
            raise ErrorIntegracionExterna("Wompi está deshabilitado.", codigo="WOMPI_DESHABILITADO")
        monto_centavos = monto_cop * 100
        moneda = "COP"

        # Firma de integridad Wompi: SHA256(referencia + monto_en_centavos + moneda + secreto_integridad)
        cadena_integridad = (
            f"{referencia_pago}{monto_centavos}{moneda}"
            f"{self._configuracion.wompi_secreto_integridad}"
        )
        firma_integridad = hashlib.sha256(cadena_integridad.encode("utf-8")).hexdigest()

        parametros = urlencode(
            {
                "public-key": self._configuracion.wompi_llave_publica,
                "currency": moneda,
                "amount-in-cents": str(monto_centavos),
                "reference": referencia_pago,
                "signature:integrity": firma_integridad,
                "redirect-url": self._configuracion.wompi_url_redireccion,
                "customer-data:email": correo_cliente,
            }
        )
        url_checkout = f"https://checkout.wompi.co/p/?{parametros}"

        return DatosCheckoutWompi(
            referencia_pago=referencia_pago,
            monto_cop=monto_cop,
            monto_centavos=monto_centavos,
            moneda=moneda,
            llave_publica=self._configuracion.wompi_llave_publica,
            firma_integridad=firma_integridad,
            url_checkout=url_checkout,
            url_redireccion=self._configuracion.wompi_url_redireccion,
        )

    async def consultar_transaccion(self, id_transaccion: str) -> dict[str, Any]:
        cfg = self._configuracion
        url = f"{cfg.wompi_url_base.rstrip('/')}/transactions/{quote(id_transaccion, safe='')}"
        try:
            async with httpx.AsyncClient(timeout=8) as cliente:
                respuesta = await cliente.get(
                    url,
                    headers={"Authorization": f"Bearer {cfg.wompi_llave_privada}"},
                )
                respuesta.raise_for_status()
                datos = respuesta.json()["data"]
                if not isinstance(datos, dict) or datos.get("id") != id_transaccion:
                    raise ValueError()
                return datos
        except (httpx.HTTPError, KeyError, ValueError):
            raise ErrorIntegracionExterna(
                "No se pudo confirmar la transacción con Wompi.", codigo="WOMPI_NO_DISPONIBLE"
            ) from None

    def validar_firma_webhook(
        self,
        payload: dict[str, Any],
        encabezado_checksum: str | None = None,
    ) -> bool:
        calculado = calcular_checksum_evento_wompi(
            payload,
            self._configuracion.wompi_secreto_eventos,
        )
        if not calculado:
            return False

        checksum_cuerpo = str(payload.get("signature", {}).get("checksum") or "").strip().lower()
        checksum_header = (encabezado_checksum or "").strip().lower()
        firmas = [valor for valor in (checksum_cuerpo, checksum_header) if valor]
        return bool(firmas) and all(hmac.compare_digest(calculado, valor) for valor in firmas)


def validar_configuracion_wompi(cfg: Configuracion) -> None:
    ambientes = {"https://sandbox.wompi.co/v1": "test", "https://production.wompi.co/v1": "prod"}
    ambiente = ambientes.get(cfg.wompi_url_base.rstrip("/"))
    if not ambiente:
        raise RuntimeError("Configuración inválida: WOMPI_URL_BASE")
    valores = (
        ("WOMPI_LLAVE_PUBLICA", cfg.wompi_llave_publica, f"pub_{ambiente}_"),
        ("WOMPI_LLAVE_PRIVADA", cfg.wompi_llave_privada, f"prv_{ambiente}_"),
        ("WOMPI_SECRETO_EVENTOS", cfg.wompi_secreto_eventos, f"{ambiente}_events_"),
        ("WOMPI_SECRETO_INTEGRIDAD", cfg.wompi_secreto_integridad, f"{ambiente}_integrity_"),
    )
    errores = [nombre for nombre, valor, prefijo in valores
               if not valor.startswith(prefijo) or not valor[len(prefijo):].strip()
               or "reemplazar" in valor.lower()]
    if cfg.wompi_monto_suscripcion_cop <= 0:
        errores.append("WOMPI_MONTO_SUSCRIPCION_COP")
    if cfg.wompi_dias_vigencia_suscripcion <= 0:
        errores.append("WOMPI_DIAS_VIGENCIA_SUSCRIPCION")
    if errores:
        raise RuntimeError("Configuración Wompi inválida: " + ", ".join(errores))
