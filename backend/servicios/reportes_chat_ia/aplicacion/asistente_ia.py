"""Caso de uso del Asistente de IA acotado 100 % al dominio de transporte."""

import unicodedata

from compartido.dominio.excepciones import ErrorConflicto, ErrorValidacion
from servicios.reportes_chat_ia.dominio.entidades import (
    ConsultaTransporte,
    RespuestaAsistente,
)
from servicios.reportes_chat_ia.dominio.puertos import (
    PuertoAsistenteIA,
    PuertoLimitadorTasa,
    PuertoRepositorioReportes,
)

MENSAJE_RECHAZO_FUERA_DOMINIO = (
    "Lo siento, soy el asistente de transporte de Busveeret y solo puedo ayudarte con "
    "preguntas sobre buses, rutas, paradas cercanas, horarios, viajes particulares o uso de la app."
)

_PALABRAS_CLAVE_TRANSPORTE = {
    "bus",
    "buses",
    "buseta",
    "ruta",
    "rutas",
    "parada",
    "paradas",
    "paradero",
    "paraderos",
    "estacion",
    "estaciones",
    "transporte",
    "movilidad",
    "abordar",
    "coger",
    "tomar",
    "llegar",
    "destino",
    "origen",
    "horario",
    "horarios",
    "turno",
    "tarifa",
    "pasaje",
    "pasajes",
    "desvio",
    "desvios",
    "trancon",
    "choque",
    "trafico",
    "eta",
    "tiempo",
    "llega",
    "cercana",
    "cercano",
    "metro",
    "terminal",
    "viaje",
    "viajes",
    "particular",
    "particulares",
    "mascota",
    "mascotas",
    "cupo",
    "cupos",
    "conductor",
    "vehiculo",
    "busveeret",
    "flota",
    "gtfs",
    "recorrido",
    "trayecto",
}

_PALABRAS_CLAVE_FUERA_DOMINIO = {
    "receta",
    "recetas",
    "cocinar",
    "pizza",
    "arepa",
    "politica",
    "presidente",
    "elecciones",
    "python",
    "javascript",
    "codigo",
    "programacion",
    "programar",
    "algoritmo",
    "chiste",
    "chistes",
    "pelicula",
    "novela",
    "futbol",
    "partido",
    "horoscopo",
    "criptomoneda",
    "bitcoin",
    "poema",
    "cancion",
}


def _normalizar_texto(texto: str) -> str:
    sin_tildes = unicodedata.normalize("NFD", texto.lower())
    return "".join(ch for ch in sin_tildes if unicodedata.category(ch) != "Mn")


def es_consulta_de_transporte(mensaje: str) -> bool:
    """Guardrail determinista de primera capa: valida si la consulta pertenece a transporte."""
    normalizado = _normalizar_texto(mensaje)
    tokens = {
        "".join(c for c in palabra if c.isalnum())
        for palabra in normalizado.split()
    }
    tokens.discard("")

    tiene_transporte = bool(tokens & _PALABRAS_CLAVE_TRANSPORTE)
    tiene_fuera_dominio = bool(tokens & _PALABRAS_CLAVE_FUERA_DOMINIO)

    if tiene_transporte:
        return True
    if tiene_fuera_dominio:
        return False

    # Frases coloquiales comunes de movilidad ("como voy a...", "donde queda...")
    frases_movilidad = ("como voy", "como llego", "donde tomo", "donde cojo", "que pasa por")
    return any(frase in normalizado for frase in frases_movilidad)


async def consultar_asistente_transporte(
    repo: PuertoRepositorioReportes,
    asistente: PuertoAsistenteIA,
    limitador_tasa: PuertoLimitadorTasa,
    usuario_id: str,
    mensaje: str,
    latitud: float | None = None,
    longitud: float | None = None,
    limite_por_minuto: int = 15,
) -> RespuestaAsistente:
    """Atiende una consulta del Chat IA inyectando paradas/rutas reales y aplicando guardrails."""
    mensaje_limpio = (mensaje or "").strip()
    if len(mensaje_limpio) < 2:
        raise ErrorValidacion("Escribe una pregunta sobre transporte, rutas o paradas cercanas.")

    permitido = await limitador_tasa.verificar_y_consumir(usuario_id, limite_por_minuto)
    if not permitido:
        raise ErrorConflicto(
            "Has superado el límite de consultas por minuto al asistente de transporte. "
            "Intenta nuevamente en unos segundos.",
            codigo="LIMITE_CONSULTAS_IA_EXCEDIDO",
        )

    if not es_consulta_de_transporte(mensaje_limpio):
        return RespuestaAsistente(
            respuesta=MENSAJE_RECHAZO_FUERA_DOMINIO,
            es_dominio_transporte=False,
            proveedor=asistente.nombre_proveedor,
            paradas_recomendadas=[],
        )

    contexto_gtfs = await repo.buscar_rutas_y_paradas_cercanas(
        latitud=latitud,
        longitud=longitud,
        radio_metros=2500.0,
        texto_consulta=mensaje_limpio,
    )

    consulta = ConsultaTransporte(
        usuario_id=usuario_id,
        mensaje=mensaje_limpio,
        latitud=latitud,
        longitud=longitud,
        contexto_rutas_gtfs=contexto_gtfs,
    )
    return await asistente.responder_consulta(consulta)
