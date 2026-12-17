"""Microservicio 02: Flota de Buses, GTFS Estático/RT, OSRM/Valhalla y Telemetría."""

from fastapi import FastAPI

app = FastAPI(
    title="Busveeret — Servicio de Flota de Buses y GTFS",
    description="Módulo 02 (pendiente de implementación en cambio 02-modulo-bus-gtfs).",
    version="0.1.0",
)


@app.get("/salud", tags=["Salud"])
async def verificar_salud() -> dict[str, str]:
    """Verifica el estado básico del microservicio."""
    return {"servicio": "flota_bus_gtfs", "estado": "preparado"}
