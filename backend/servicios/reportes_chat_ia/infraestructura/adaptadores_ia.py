"""Adaptadores LLM detrás del puerto hexagonal `PuertoAsistenteIA` (Gemini y Ollama)."""

import httpx

from compartido.configuracion import Configuracion
from servicios.reportes_chat_ia.dominio.entidades import (
    ConsultaTransporte,
    ContextoRutaParada,
    RespuestaAsistente,
)
from servicios.reportes_chat_ia.dominio.puertos import PuertoAsistenteIA

INSTRUCCION_SISTEMA_TRANSPORTE = (
    "Eres el asistente virtual oficial de Busveeret en Colombia. "
    "Responde únicamente preguntas sobre transporte público, rutas de bus, paradas cercanas, "
    "horarios, viajes particulares y uso de la app Busveeret. "
    "Si el usuario pregunta sobre cualquier otro tema (recetas, política, programación, chistes, etc.), "
    "declina amablemente y recuerda que solo asistes en temas de transporte. "
    "Usa exclusivamente las rutas y paradas reales provistas en el contexto; nunca inventes rutas."
)


def _formatear_contexto_gtfs(paradas: list[ContextoRutaParada]) -> str:
    if not paradas:
        return "No hay rutas o paradas registradas en el radio de búsqueda actual."
    lineas = []
    for item in paradas:
        parada_txt = f", parada cercana: '{item.parada_cercana}'" if item.parada_cercana else ""
        lineas.append(
            f"- Ruta '{item.nombre_ruta}' ({item.origen} -> {item.destino})"
            f"{parada_txt} a {item.distancia_metros:.0f} m."
        )
    return "\n".join(lineas)


def _construir_respuesta_contextual_local(consulta: ConsultaTransporte) -> str:
    """Respuesta determinista basada en datos reales GTFS cuando no hay API externa configurada."""
    if not consulta.contexto_rutas_gtfs:
        return (
            "No encontré rutas o paradas registradas cerca de tu ubicación actual. "
            "Intenta activar tu GPS o buscar directamente por nombre de ruta en el mapa de Busveeret."
        )
    mejor = consulta.contexto_rutas_gtfs[0]
    detalle_parada = (
        f"en la parada '{mejor.parada_cercana}'"
        if mejor.parada_cercana
        else f"en el corredor {mejor.origen} - {mejor.destino}"
    )
    otras = ""
    if len(consulta.contexto_rutas_gtfs) > 1:
        nombres = ", ".join(r.nombre_ruta for r in consulta.contexto_rutas_gtfs[1:3])
        otras = f" También tienes cerca: {nombres}."
    return (
        f"Te recomiendo abordar la ruta '{mejor.nombre_ruta}' ({mejor.origen} → {mejor.destino}) "
        f"{detalle_parada}, ubicada a aproximadamente {mejor.distancia_metros:.0f} metros de ti.{otras}"
    )


class AdaptadorGemini(PuertoAsistenteIA):
    """Adaptador inicial con Google Gemini detrás de `PuertoAsistenteIA`."""

    def __init__(self, configuracion: Configuracion) -> None:
        self._api_key = configuracion.gemini_api_key.strip()
        self._modelo = configuracion.gemini_modelo
        self._url_base = configuracion.gemini_url_base.rstrip("/")
        self._timeout = configuracion.ia_timeout_segundos

    @property
    def nombre_proveedor(self) -> str:
        return "gemini"

    async def responder_consulta(self, consulta: ConsultaTransporte) -> RespuestaAsistente:
        contexto_txt = _formatear_contexto_gtfs(consulta.contexto_rutas_gtfs)
        if not self._api_key:
            return RespuestaAsistente(
                respuesta=_construir_respuesta_contextual_local(consulta),
                es_dominio_transporte=True,
                proveedor=self.nombre_proveedor,
                paradas_recomendadas=list(consulta.contexto_rutas_gtfs),
            )

        url = f"{self._url_base}/models/{self._modelo}:generateContent"
        prompt_usuario = (
            f"Contexto real de rutas/paradas cercanas:\n{contexto_txt}\n\n"
            f"Pregunta del pasajero: {consulta.mensaje}"
        )
        cuerpo = {
            "system_instruction": {"parts": [{"text": INSTRUCCION_SISTEMA_TRANSPORTE}]},
            "contents": [{"role": "user", "parts": [{"text": prompt_usuario}]}],
            "generationConfig": {"temperature": 0.2, "maxOutputTokens": 250},
        }
        try:
            async with httpx.AsyncClient(timeout=self._timeout) as cliente:
                resp = await cliente.post(url, headers={"x-goog-api-key": self._api_key}, json=cuerpo)
                resp.raise_for_status()
                datos = resp.json()
                texto = (
                    datos.get("candidates", [{}])[0]
                    .get("content", {})
                    .get("parts", [{}])[0]
                    .get("text", "")
                    .strip()
                )
        except Exception:
            texto = ""

        return RespuestaAsistente(
            respuesta=texto or _construir_respuesta_contextual_local(consulta),
            es_dominio_transporte=True,
            proveedor=self.nombre_proveedor,
            paradas_recomendadas=list(consulta.contexto_rutas_gtfs),
        )


class AdaptadorOllamaOpenSource(PuertoAsistenteIA):
    """Adaptador Open Source (Ollama / vLLM self-hosted) intercambiable por configuración."""

    def __init__(self, configuracion: Configuracion) -> None:
        self._url_base = configuracion.ollama_url_base.rstrip("/")
        self._modelo = configuracion.ollama_modelo
        self._timeout = configuracion.ia_timeout_segundos

    @property
    def nombre_proveedor(self) -> str:
        return "ollama_opensource"

    async def responder_consulta(self, consulta: ConsultaTransporte) -> RespuestaAsistente:
        contexto_txt = _formatear_contexto_gtfs(consulta.contexto_rutas_gtfs)
        prompt_usuario = (
            f"Contexto real de rutas/paradas cercanas:\n{contexto_txt}\n\n"
            f"Pregunta del pasajero: {consulta.mensaje}"
        )
        cuerpo = {
            "model": self._modelo,
            "stream": False,
            "messages": [
                {"role": "system", "content": INSTRUCCION_SISTEMA_TRANSPORTE},
                {"role": "user", "content": prompt_usuario},
            ],
        }
        try:
            async with httpx.AsyncClient(timeout=self._timeout) as cliente:
                resp = await cliente.post(f"{self._url_base}/api/chat", json=cuerpo)
                resp.raise_for_status()
                texto = (resp.json().get("message") or {}).get("content", "").strip()
        except Exception:
            texto = ""

        return RespuestaAsistente(
            respuesta=texto or _construir_respuesta_contextual_local(consulta),
            es_dominio_transporte=True,
            proveedor=self.nombre_proveedor,
            paradas_recomendadas=list(consulta.contexto_rutas_gtfs),
        )


def crear_adaptador_ia(configuracion: Configuracion) -> PuertoAsistenteIA:
    """Fábrica que selecciona el adaptador LLM por configuración sin tocar lógica de negocio."""
    proveedor = (configuracion.ia_proveedor or "gemini").lower().strip()
    if proveedor in ("ollama", "ollama_opensource", "vllm"):
        return AdaptadorOllamaOpenSource(configuracion)
    return AdaptadorGemini(configuracion)
