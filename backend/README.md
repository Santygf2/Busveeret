# Backend Busveeret — Monorepo de Microservicios Hexagonales (FastAPI)

Este directorio contiene los 4 microservicios del MVP de **Busveeret**, estructurados con **Arquitectura Hexagonal** (`dominio/`, `aplicacion/`, `infraestructura/`) y un paquete común `compartido/`.

## Estructura

- `compartido/`: configuración, excepciones de dominio, roles, seguridad JWT, clientes async de PostgreSQL (`asyncpg`) y Redis, almacenamiento de archivos y middlewares de autorización.
- `servicios/autenticacion_core/` (puerto `8001`): Módulo 01 — Autenticación multi-rol, empresas, suscripción Wompi (COP) y panel SuperAdmin.
- `servicios/flota_bus_gtfs/` (puerto `8002`): Módulo 02 — Flota de buses, GTFS estático/RT, OSRM/Valhalla y telemetría.
- `servicios/viajes_particulares/` (puerto `8003`): Módulo 03 — Viajes particulares, mascotas con carnet y cupos atómicos.
- `servicios/reportes_chat_ia/` (puerto `8004`): Módulo 04 — Reportes tipo Waze (5 min / <= 30 m) y Chat IA hexagonal.

## Propiedad por módulo en Backend (cero conflictos de merge)

Los 4 microservicios se organizan por **contexto acotado** (`8001–8004`), no por rol. Cada integrante (y su agente IA) debe editar **únicamente los archivos de su rol** y respetar la zona compartida definida en `../.github/CODEOWNERS` y `backend/AGENTS.md`:

| Módulo / Rol | Responsable | Archivos exclusivos en `backend/servicios/` |
| :--- | :--- | :--- |
| **Empresa** | **Alejandro Moreno** (`@jmorenoyepes-ai`) | `autenticacion_core/` (`aplicacion/casos_uso_empresas.py`, `infraestructura/routers/empresas.py`) y `flota_bus_gtfs/` (`aplicacion/casos_uso_flota.py`, `infraestructura/routers/flota_empresa.py`) |
| **Conductor Bus** | **Marlon Palacios** (`@marlon777-design`) | `flota_bus_gtfs/` (`aplicacion/casos_uso_conductor.py`, `infraestructura/routers/conductor_bus.py`) |
| **Conductor Particular** | **Santiago Grajales** (`@Santygf2`) | `viajes_particulares/` (`aplicacion/rutas_particulares.py`, `infraestructura/rutas_particulares.py`) |
| **Pasajero** | **Keren Becerra** (`@kerenacademico`) | `flota_bus_gtfs/` (`aplicacion/casos_uso_pasajero.py`, `infraestructura/routers/pasajero_buses.py`), `viajes_particulares/` (`mascotas.py`, `reservas_particulares.py`, `rutas_mascotas.py`, `rutas_reservas.py`) y `reportes_chat_ia/` |

**Zona compartida (solo con PR coordinado):** `compartido/`, `migraciones/`, `docker-compose.yml`, `main.py`, `dependencias.py`, `dominio/`, `repositorios_postgres.py`, `esquemas_http.py` y `autenticacion_core` (auth base y superadmin).

## Ejecución local rápida (sin instalar PostgreSQL ni Redis)

> Para agentes IA (**Antigravity**, **Codex** y **Claude Code**), consultar también `backend/AGENTS.md`, `../AGENTS.md` y `../CLAUDE.md`.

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

## Arranque por entorno

Ejecuta los comandos desde `backend/`. Crea `.env` con `umask 077 && cp .env.example .env` al instalar por primera vez. Compose pasa sus valores a los cuatro servicios. Con Uvicorn, el proceso carga `.env` del directorio actual y las variables del proceso tienen prioridad. Compose usa los nombres `postgres`, `redis` y `correo` en su red. Con Uvicorn en el host, usa URLs de servicios accesibles desde el host.

### Local con PostgreSQL, Redis y correo capturado

Si `.env` ya apunta a Supabase o Redis externos, prepara una configuración separada para el ensayo. El perfil `local` activa contenedores, pero las URLs de conexión salen del archivo de entorno. El siguiente bloque selecciona la plantilla local, aísla los volúmenes con un nombre de proyecto propio y mantiene los puertos accesibles solo desde este equipo:

```bash
export ARCHIVO_ENTORNO_BACKEND="$(mktemp)"
cp .env.example "$ARCHIVO_ENTORNO_BACKEND"
compose_local() {
  docker compose --env-file "$ARCHIVO_ENTORNO_BACKEND" -p busveeret-local "$@"
}
```

Para iniciar sin correo, conserva `OTP_MODO_ENTREGA=local` y omite el contenedor `correo`. Este modo guarda el último código solo en memoria y está pensado para pruebas automatizadas. Para capturar el correo local, prepara un certificado:

```bash
mkdir -p certificados_locales
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj /CN=correo \
  -addext subjectAltName=DNS:correo -keyout certificados_locales/correo.key \
  -out certificados_locales/correo.pem
```

En el archivo indicado por `ARCHIVO_ENTORNO_BACKEND` pon `OTP_MODO_ENTREGA=smtp`, `SMTP_HOST=correo`, `SMTP_PUERTO=1025`, `SMTP_SEGURIDAD=starttls`, `SSL_CERT_FILE=/certificados/correo.pem` y deja vacíos usuario y contraseña. El certificado y la clave local quedan fuera de Git.

```bash
compose_local --profile local up -d --wait postgres redis correo
compose_local run --rm migraciones
compose_local up -d --build autenticacion-core flota-bus-gtfs viajes-particulares reportes-chat-ia
curl -fsS http://127.0.0.1:8001/salud
curl -fsS -H 'Content-Type: application/json' -d '{"correo":"piloto@example.org"}' \
  http://127.0.0.1:8001/autenticacion/otp/solicitar
```

El correo aparece en Mailpit, en `http://127.0.0.1:8025`. Los demás servicios tienen `/salud` y `/docs` en `8002` a `8004`. Si un puerto está ocupado, cambia `PUERTO_AUTH`, `PUERTO_FLOTA`, `PUERTO_PARTICULARES`, `PUERTO_REPORTES` o `PUERTO_MAILPIT` en el archivo temporal y usa el puerto resultante. Al terminar, ejecuta `compose_local --profile local down`, borra el archivo temporal y ejecuta `unset ARCHIVO_ENTORNO_BACKEND` antes de volver al entorno externo.

### Supabase y Redis externos

1. Completa `DATABASE_URL` y `REDIS_URL` en `.env`. Supabase proporciona la URI y el usuario en **Connect**. Usa TLS con `sslmode=require`. Para aplicar DDL usa preferiblemente conexión directa o Session Pooler. La aplicación también admite Transaction Pooler en 6543.
2. Ejecuta `docker compose run --rm migraciones` desde `backend/`. En Supabase puedes ejecutar [el SQL inicial](migraciones/001_esquema_inicial_postgis.sql) en el editor del proyecto con el rol autorizado. Una segunda ejecución es idempotente para el mismo esquema. Si ya existen tablas distintas, respáldalas y revisa la compatibilidad antes. Este SQL no importa registros de MongoDB.
3. Usa `docker compose up -d --build` sin perfil local, o los comandos Uvicorn de arriba con `MODO_MEMORIA=false`. El backend verifica al arrancar que PostgreSQL tenga el esquema y que Redis responda.
4. En un hosting, define estas mismas variables por servicio en su gestor de secretos. La contraseña de PostgreSQL, la URL autenticada de Redis, los secretos de JWT y las credenciales de los proveedores pertenecen al gestor. Si usas Docker Compose, el proxy HTTPS debe tener acceso a los puertos publicados. Los cuatro servicios comparten `JWT_SECRETO` y los mismos PostgreSQL y Redis.

En producción el arranque rechaza `MODO_MEMORIA=true`, credenciales de base de ejemplo, JWT de plantilla, CORS abierto, OTP local y OAuth simulado. El almacenamiento local usa volúmenes en Auth y Particulares. Si cambias `ALMACENAMIENTO_DIRECTORIO_LOCAL`, monta el volumen en esa ruta. Las URLs de archivos deben apuntar a una capa de descarga autorizada de tu hosting si esos archivos se van a consultar. No publiques los volúmenes de certificados o carnets como un directorio estático abierto.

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

## Proveedores externos para el piloto

- **OSRM:** usa `RUTEO_MOTOR=osrm` y `RUTEO_URL_BASE` con la URL del motor. El grafo debe cubrir las rutas que se probarán. Cuando el motor no encuentra vías cercanas, se usa el respaldo si `RUTEO_USAR_FALLBACK_LOCAL=true`.
- **Wompi:** usa las cuatro credenciales Sandbox de la plantilla. Registra en el panel de Wompi la URL HTTPS pública de `/empresas/webhooks/wompi` y verifica una transacción de prueba y su evento.
- **Gemini:** configura `GEMINI_API_KEY` y un `GEMINI_MODELO` disponible en tu proyecto. Para verificar Gemini, comprueba una respuesta directa del proveedor, ya que el adaptador también puede responder con contexto local.
- **Google y Apple:** configura `OAUTH_GOOGLE_CLIENT_ID` y `OAUTH_APPLE_CLIENT_ID` con las audiencias de los ID tokens que solicita la app. Activa la verificación de firmas con `OAUTH_MODO_PRUEBAS=false`. Verifica el inicio de sesión desde el cliente que emite esos tokens.
- **OTP por correo:** configura `OTP_MODO_ENTREGA=smtp` y completa las variables `SMTP_*` con un remitente autorizado. Usuario y contraseña deben ir juntos o ambos vacíos si el relay permite entrega sin autenticación. El TLS y la validación del certificado son obligatorios. `SMTP_SEGURIDAD=starttls` suele usar el puerto 587 y `tls` el 465. Verifica la recepción en un buzón de prueba controlado por el equipo.
