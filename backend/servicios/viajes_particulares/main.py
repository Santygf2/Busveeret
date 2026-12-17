"""Microservicio 03: Viajes Particulares, Mascotas con Carnet y Cupos Atómicos."""

from fastapi import FastAPI

app = FastAPI(
    title="Busveeret — Servicio de Viajes Particulares",
    description="Módulo 03 (pendiente de implementación en cambio 03-modulo-particular).",
    version="0.1.0",
)


@app.get("/salud", tags=["Salud"])
async def verificar_salud() -> dict[str, str]:
    """Verifica el estado básico del microservicio."""
    return {"servicio": "viajes_particulares", "estado": "preparado"}
