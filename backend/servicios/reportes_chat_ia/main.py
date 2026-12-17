"""Microservicio 04: Reportes Colaborativos (5 min / 30 m) y Chat IA Hexagonal."""

from fastapi import FastAPI

app = FastAPI(
    title="Busveeret — Servicio de Reportes y Chat IA",
    description="Módulo 04 (pendiente de implementación en cambio 04-reportes-y-chat-ia).",
    version="0.1.0",
)


@app.get("/salud", tags=["Salud"])
async def verificar_salud() -> dict[str, str]:
    """Verifica el estado básico del microservicio."""
    return {"servicio": "reportes_chat_ia", "estado": "preparado"}
