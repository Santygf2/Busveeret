"""Adaptador de pasarela de pagos Wompi (Colombia, COP) y validación criptográfica de webhooks."""

import hashlib
import hmac
from typing import Any
from urllib.parse import urlencode

from compartido.configuracion import Configuracion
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

        checksum_cuerpo = str(payload.get("signature", {}).get("checksum", "")).strip().lower()
        if not checksum_cuerpo:
            return False

        coincide_cuerpo = hmac.compare_digest(calculado.lower(), checksum_cuerpo)
        if not coincide_cuerpo:
            return False

        if encabezado_checksum is not None:
            return hmac.compare_digest(calculado.lower(), encabezado_checksum.strip().lower())

        return True
