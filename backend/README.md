# Backend Busveeret — Monorepo de Microservicios Hexagonales (FastAPI)

Este directorio contiene los 4 microservicios del MVP de **Busveeret**, estructurados con **Arquitectura Hexagonal** (`dominio/`, `aplicacion/`, `infraestructura/`) y un paquete común `compartido/`.

## Estructura

- `compartido/`: configuración, excepciones de dominio, roles, seguridad JWT, clientes async de PostgreSQL (`asyncpg`) y Redis, almacenamiento de archivos y middlewares de autorización.
- `servicios/autenticacion_core/` (puerto `8001`): Módulo 01 — Autenticación multi-rol, empresas, suscripción Wompi (COP) y panel SuperAdmin.
- `servicios/flota_bus_gtfs/` (puerto `8002`): Módulo 02 — Flota de buses, GTFS estático/RT, OSRM/Valhalla y telemetría.
- `servicios/viajes_particulares/` (puerto `8003`): Módulo 03 — Viajes particulares, mascotas con carnet y cupos atómicos.
- `servicios/reportes_chat_ia/` (puerto `8004`): Módulo 04 — Reportes tipo Waze (5 min / <= 30 m) y Chat IA hexagonal.

## Ejecución local rápida (sin instalar PostgreSQL ni Redis)

> Para agentes IA (**Codex** y **Antigravity**), consultar también `backend/AGENTS.md`.

### Linux / macOS (bash)

```bash
cd backend
export MODO_MEMORIA=true
# Módulo 01 (Auth, Empresas Wompi, SuperAdmin) -> http://127.0.0.1:8001/docs
./.venv/bin/uvicorn servicios.autenticacion_core.main:app --reload --port 8001

# Módulo 02 (Flota Bus, GTFS-RT, WebSockets) -> http://127.0.0.1:8002/docs
./.venv/bin/uvicorn servicios.flota_bus_gtfs.main:app --reload --port 8002

# Módulo 03 (Viajes Particulares, Mascotas y Cupos Atómicos) -> http://127.0.0.1:8003/docs
./.venv/bin/uvicorn servicios.viajes_particulares.main:app --reload --port 8003

# Módulo 04 (Reportes Waze 5 min / 30 m y Chat IA) -> http://127.0.0.1:8004/docs
./.venv/bin/uvicorn servicios.reportes_chat_ia.main:app --reload --port 8004
```

### Windows (PowerShell)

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

## Persistencia en Supabase

1. Crea el proyecto Supabase y ejecuta [la migración inicial](migraciones/001_esquema_inicial_postgis.sql) en el editor SQL del proyecto.
2. Crea `.env` a partir de `.env.example`. Configura `MODO_MEMORIA=false` y guarda en `DATABASE_URL` la URI PostgreSQL del panel **Connect**, con `sslmode=require`. Usa conexión directa o Session Pooler para un servidor de larga duración. Transaction Pooler (6543) también está soportado y desactiva la caché de sentencias.
3. Ajusta `REDIS_URL` y las credenciales de los proveedores que uses. Mantén `.env` local.
4. Ejecuta `docker compose up --build` desde `backend/` o levanta los cuatro servicios con Uvicorn. Compose usa su propio contenedor Redis. Comprueba `/salud` y `/docs` en los puertos 8001 a 8004.

Los servicios acceden a las tablas mediante SQL en el esquema privado `busveeret`. La migración crea el esquema y no importa registros de una instancia MongoDB existente.

## Ejecución de pruebas

```bash
# Linux / macOS
cd backend && ./.venv/bin/pytest -v
```

```powershell
# Windows (PowerShell)
cd backend
.\.venv\Scripts\pytest.exe -v
```
