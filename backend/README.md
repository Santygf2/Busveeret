# Backend Busveeret — Monorepo de Microservicios Hexagonales (FastAPI)

Este directorio contiene los 4 microservicios del MVP de **Busveeret**, estructurados con **Arquitectura Hexagonal** (`dominio/`, `aplicacion/`, `infraestructura/`) y un paquete común `compartido/`.

## Estructura

- `compartido/`: configuración, excepciones de dominio, roles, seguridad JWT, clientes async de MongoDB (`Motor`) y Redis, almacenamiento de archivos y middlewares de autorización.
- `servicios/autenticacion_core/` (puerto `8001`): Módulo 01 — Autenticación multi-rol, empresas, suscripción Wompi (COP) y panel SuperAdmin.
- `servicios/flota_bus_gtfs/` (puerto `8002`): Módulo 02 — Flota de buses, GTFS estático/RT, OSRM/Valhalla y telemetría.
- `servicios/viajes_particulares/` (puerto `8003`): Módulo 03 — Viajes particulares, mascotas con carnet y cupos atómicos.
- `servicios/reportes_chat_ia/` (puerto `8004`): Módulo 04 — Reportes tipo Waze (5 min / <= 30 m) y Chat IA hexagonal.

## Ejecución local rápida (sin instalar MongoDB ni Redis)

```powershell
cd backend
$env:MODO_MEMORIA="true"
# Módulo 01 (Auth, Empresas Wompi, SuperAdmin) -> http://127.0.0.1:8001/docs
.\.venv\Scripts\uvicorn.exe servicios.autenticacion_core.main:app --reload --port 8001

# Módulo 02 (Flota Bus, GTFS-RT, WebSockets) -> http://127.0.0.1:8002/docs
.\.venv\Scripts\uvicorn.exe servicios.flota_bus_gtfs.main:app --reload --port 8002

# Módulo 03 (Viajes Particulares, Mascotas y Cupos Atómicos) -> http://127.0.0.1:8003/docs
.\.venv\Scripts\uvicorn.exe servicios.viajes_particulares.main:app --reload --port 8003

# Módulo 04 (Reportes Waze 5 min / 30 m y Chat IA) -> http://127.0.0.1:8004/docs
.\.venv\Scripts\uvicorn.exe servicios.reportes_chat_ia.main:app --reload --port 8004
```

## Ejecución de pruebas

```powershell
cd backend
.\.venv\Scripts\pytest.exe -v
```
