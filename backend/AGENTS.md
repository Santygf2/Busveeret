# backend/AGENTS.md — Contexto y Reglas de Backend Busveeret (Antigravity, Codex y Claude Code)

> Si estás ejecutando **Antigravity**, **Codex** o **Claude Code** para trabajar en el backend de **Busveeret**, este archivo contiene todo el contexto operativo necesario. **No modifiques ningún archivo dentro de `../frontend/` ni `../aplicaciones/`.**

## 1. Estado Actual del Backend y Propiedad por Rol (Equipo de 4 Personas)

Los **4 microservicios** del MVP están implementados y validados bajo **Arquitectura Hexagonal** (`dominio/`, `aplicacion/`, `infraestructura/`) más el paquete común `compartido/`:

| Módulo OpenSpec | Servicio | Puerto | Estado OpenSpec |
| :--- | :--- | :---: | :--- |
| `01-arquitectura-core-y-auth` | `servicios/autenticacion_core/` | `8001` | Activo (Backend `[x]`) |
| `02-modulo-bus-gtfs` | `servicios/flota_bus_gtfs/` | `8002` | Activo (Backend `[x]`) |
| `03-modulo-particular` | `servicios/viajes_particulares/` | `8003` | Archivado (`openspec/changes/archive/`) |
| `04-reportes-y-chat-ia` | `servicios/reportes_chat_ia/` | `8004` | Archivado (`openspec/changes/archive/`) |

### Mapa de propiedad de archivos para los 4 integrantes (cero conflictos de merge)
Los 4 microservicios se mantienen separados por **contexto acotado** (`8001–8004` en `docker-compose.yml`). Dentro de ellos, cada integrante solo edita los casos de uso y routers de su rol:

- **Empresa (Alejandro Moreno):** `autenticacion_core` (`casos_uso_empresas.py`, `routers/empresas.py`) y `flota_bus_gtfs` (`casos_uso_flota.py`, `routers/flota_empresa.py`).
- **Conductor Bus (Marlon Palacios):** `flota_bus_gtfs` (`casos_uso_conductor.py`, `routers/conductor_bus.py`).
- **Conductor Particular (Santiago Grajales):** `viajes_particulares` (`aplicacion/rutas_particulares.py`, `infraestructura/rutas_particulares.py`).
- **Pasajero (Keren Becerra):** `flota_bus_gtfs` (`casos_uso_pasajero.py`, `routers/pasajero_buses.py`), `viajes_particulares` (`mascotas.py`, `reservas_particulares.py`, `rutas_mascotas.py`, `rutas_reservas.py`) y `reportes_chat_ia/`.
- **Zona compartida Backend (solo con PR coordinado):** `compartido/`, `migraciones/`, `docker-compose.yml`, `main.py`, `dependencias.py`, `dominio/`, `repositorios_postgres.py`, `esquemas_http.py` y `autenticacion_core` (auth base y superadmin).

**No ejecutes `openspec-archive-change` sobre los cambios activos (`01` y `02`) sin acuerdo del equipo.**

## 2. Stack Tecnológico y Puertos Hexagonales

- **Framework:** Python 3.11+ async + FastAPI + Pydantic.
- **Base de datos principal:** Supabase (PostgreSQL + PostGIS), con `asyncpg`, índices geoespaciales GiST, restricciones únicas y transacciones SQL.
- **Tiempo real y caché:** WebSockets + Redis Pub/Sub (`ruta:{ruta_id}`, `empresa:{empresa_id}`), OTP con TTL, revocación de sesiones JWT, ventana deslizante GPS y rate limiting.
- **Mapas y ruteo Open Source:** OpenStreetMap + GTFS estático / GTFS-Realtime (`GTFS-RT`) + motor self-hosted `OSRM` o `Valhalla` (con fallback local configurable).
- **Almacenamiento de archivos:** puerto `PuertoAlmacenamientoArchivos` (adaptador local / MinIO S3; en PostgreSQL solo se guarda la URL/clave).
- **Asistente IA:** puerto `PuertoAsistenteIA` con `AdaptadorGemini` e intercambiable a `AdaptadorOllama` sin tocar lógica de negocio ni contratos HTTP.
- **Pagos:** Wompi (Colombia, `COP`) exclusivamente B2B para suscripción/renovación de empresas de bus con webhook firmado HMAC e idempotencia por `referencia_pago`. Los pasajeros pagan en efectivo o acuerdo directo.

## 3. Reglas de Negocio Críticas (No Romper)

1. **Idioma:** todo código (clases, funciones, variables, modelos, endpoints, mensajes y comentarios) en **español**.
2. **Auth multi-rol (`8001`):**
   - Pasajero y Conductor Particular comparten cuenta; nacen con rol base `pasajero`.
   - Alternancia `pasajero <-> conductor_particular` sin cerrar sesión emitiendo nuevos JWT validados en BD; bloqueada si el estado de conductor no es `aprobado` por `superadmin`.
   - `admin_empresa`: registro con razón social, NIT único, correo corporativo único → genera `codigo_empresa` único y estado `pendiente_pago`.
   - `conductor_bus`: login únicamente con `cedula + codigo_empresa` (sin correo ni contraseña), bloqueado si el conductor no está activo o la empresa no tiene suscripción Wompi activa / está suspendida.
   - `superadmin`: aprueba/rechaza conductores particulares (motivo obligatorio en rechazo) y audita/suspende/reactiva empresas.
3. **Flota Bus y GTFS-RT (`8002`):**
   - Inicio de ruta permitido solo desde **10 minutos antes** del inicio del turno.
   - Bloqueo si la duración estimada de la ruta impide finalizar antes del fin del turno.
   - Paradas opcionales (`usa_paradas` + GeoJSON) y desvíos temporales en vivo.
   - Alertas de voz por umbrales de ETA (`5 min`, `3 min`, `< 1 min`) con deduplicación por `viaje_bus_id`.
4. **Viajes Particulares y Mascotas (`8003`):**
   - Mascota con fotografía obligatoria del carnet de vacunas; bloquear solicitud con mascota si el pasajero no tiene ninguna registrada.
   - Modalidades `en_curso` y `programada`.
   - Control atómico de cupos en `rutas_particulares` con una actualización SQL condicionada a `cupos_disponibles >= N` al aceptar la reserva. La transición de estado y el ajuste de cupos se confirman en la misma transacción al aceptar, cancelar o completar. La liberación respeta `capacidad_total`.
5. **Reportes Waze y Chat IA (`8004`):**
   - Reportes de conductor de bus pasan a `activo` de inmediato.
   - Reportes de pasajero (`choque`, `falla_bus`, `bus_parado`) inician en `pendiente_validacion` y solo pasan a `activo` si la ventana deslizante GPS en Redis confirma `>= 5 min` dentro de un radio `<= 30 m` (Haversine); si se desplaza `> 30 m` antes de los 5 min, se marca `descartado`. Expiran si el bus avanza `> 100 m` o finaliza el viaje.
   - Chat IA acotado estrictamente a transporte y Busveeret (guardrail en dos capas + rate limiting por usuario en Redis).

## 4. Comandos Operativos en Linux (`backend/`)

Ejecutar desde `backend/` en la raíz del repositorio:

```bash
# 1. Ejecutar suite completa de pruebas (deben pasar 54/54)
./.venv/bin/pytest -v

# 2. Crear archivo de entorno real a partir de la plantilla
test -f .env || (umask 077 && cp .env.example .env)
# Configurar MODO_MEMORIA=false, DATABASE_URL, REDIS_URL, JWT_SECRETO, WOMPI_* y GEMINI_API_KEY
# Aplicar migraciones/001_esquema_inicial_postgis.sql en Supabase antes de arrancar

# 3. Levantar los 4 microservicios (en modo memoria para pruebas locales sin BD, prefijar MODO_MEMORIA=true)
./.venv/bin/uvicorn servicios.autenticacion_core.main:app --reload --host 0.0.0.0 --port 8001
./.venv/bin/uvicorn servicios.flota_bus_gtfs.main:app --reload --host 0.0.0.0 --port 8002
./.venv/bin/uvicorn servicios.viajes_particulares.main:app --reload --host 0.0.0.0 --port 8003
./.venv/bin/uvicorn servicios.reportes_chat_ia.main:app --reload --host 0.0.0.0 --port 8004

# 4. Verificar salud y Swagger OpenAPI
curl -s http://127.0.0.1:8001/salud
curl -s http://127.0.0.1:8002/salud
curl -s http://127.0.0.1:8003/salud
curl -s http://127.0.0.1:8004/salud
# Swagger UI: http://127.0.0.1:800{1,2,3,4}/docs
```

## 5. Flujo con OpenSpec (Antigravity, Codex y Claude Code)

- Para explorar/dudar antes de editar: `/openspec-explore` (Antigravity), `$openspec-explore` (Codex) o `.agents/skills/openspec-explore/SKILL.md` (Claude Code).
- Para aplicar tareas de un cambio: `/openspec-apply-change`, `$openspec-apply-change` o `.agents/skills/openspec-apply-change/SKILL.md`.
- Para ajustar especificaciones/diseño si cambia un contrato con Flutter: `/openspec-update-change`, `$openspec-update-change` o `.agents/skills/openspec-update-change/SKILL.md`.
- Mantener los contratos OpenAPI estables o coordinar cualquier cambio con los integrantes de `frontend/` antes de modificar endpoints o esquemas de respuesta.
