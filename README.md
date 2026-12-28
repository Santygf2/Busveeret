# Busveeret — Guía de Estructura y Trabajo en Equipo (4 Módulos)

Este repositorio utiliza **Spec-Driven Development (OpenSpec)** y está organizado para que **4 integrantes del equipo** —apoyados por **Antigravity**, **Codex** y **Claude Code**— trabajen en paralelo **sin conflictos al hacer `git merge`**, cada uno dentro de su módulo asignado:

1. **Empresa** (`empresa`)
2. **Conductor Bus** (`conductor_bus`)
3. **Conductor Particular** (`conductor_particular`)
4. **Pasajero** (`pasajero`)

---

## 1. Propiedad Estricta por Módulo (Regla para Humanos y Agentes IA)

Cada integrante (y su agente en **Antigravity**, **Codex** o **Claude Code**) debe editar **únicamente las carpetas/archivos de su módulo asignado**. Las zonas compartidas no deben modificarse sin acuerdo previo del equipo.

| Módulo / Rol | Responsable | Carpeta exclusiva en Frontend (`frontend/`) | Pruebas Frontend (`frontend/test/`) | Archivos de su rol en Backend (`backend/servicios/`) | Rama recomendada |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Empresa** *(listo en `main` `94cff7b`)* | **Alejandro Moreno** | `lib/modulos/empresa/` *(registro 3 pasos, pago Wompi, mapa vivo, pulso de rutas, pendientes, conductores, rutas y desvíos)* | `test/modulos/empresa/` | `autenticacion_core/` (`casos_uso_empresas.py`, `routers/empresas.py`) y `flota_bus_gtfs/` (`casos_uso_flota.py`, `routers/flota_empresa.py`) | `feat/empresa-*` |
| **Conductor Bus** | **Marlon Palacios** | `lib/modulos/conductor_bus/` *(incluye `rutas_conductor_bus.dart`, acceso con cédula+código y cabina en vivo)* | `test/modulos/conductor_bus/` | `flota_bus_gtfs/` (`casos_uso_conductor.py`, `routers/conductor_bus.py`) | `feat/conductor-bus-*` |
| **Conductor Particular** | **Santiago Grajales** | `lib/modulos/conductor_particular/` *(incluye `rutas_conductor_particular.dart`, certificados y gestión de rutas)* | `test/modulos/conductor_particular/` | `viajes_particulares/` (`aplicacion/rutas_particulares.py`, `infraestructura/rutas_particulares.py`) | `feat/conductor-particular-*` |
| **Pasajero** | **Keren Becerra** | `lib/modulos/pasajero/` *(incluye `rutas_pasajero.dart`, registro, cascarón 5 tabs, buses, particulares, mascotas, alertas Waze y Chat IA)* | `test/modulos/pasajero/` | `flota_bus_gtfs/` (`casos_uso_pasajero.py`, `routers/pasajero_buses.py`), `viajes_particulares/` (`mascotas.py`, `reservas_particulares.py`, `rutas_mascotas.py`, `rutas_reservas.py`) y `reportes_chat_ia/` | `feat/pasajero-*` |

### Carpetas compartidas (NO modificar sin coordinar en el equipo)

| Carpeta | Contenido | Regla |
| :--- | :--- | :--- |
| `frontend/lib/nucleo/` y `frontend/lib/app/` | Tema, red, validadores, widgets base y `enrutador_app.dart` (solo ensambla las 4 rutas modulares). | Leer/importar libremente; editar solo con acuerdo previo. |
| `frontend/lib/modulos/autenticacion/`, `flota_bus/`, `particulares/`, `reportes_ia/`, `superadmin/` | Repositorios, modelos compartidos, mapa OSM, bienvenida, acceso general y SuperAdmin. | Infraestructura transversal compartida entre los 4 roles. Coordinar antes de cambiar contratos. |
| `backend/compartido/`, `backend/migraciones/`, `backend/docker-compose.yml`, `auth` base y `superadmin` | Persistencia PostgreSQL/PostGIS, JWT, OTP, OAuth, Redis, `autenticacion_core` (auth base y superadmin), esquema SQL y puertos `8001–8004`. | **Zona compartida:** no romper contratos ni puertos; solo modificar mediante PR coordinado con el equipo. Los 4 microservicios se mantienen por contexto acotado (`autenticacion_core`, `flota_bus_gtfs`, `viajes_particulares`, `reportes_chat_ia`). |
| `openspec/` | Fuente única de verdad (especificaciones, diseños y tareas). | Leer siempre antes de programar; solo editar si se acuerda un cambio de especificación. |
| `aplicaciones/` | Proyectos base (`BusVeeret` Android y `BusVeeret-iOS`) para ingeniería inversa (en `.gitignore`). | **Solo lectura. Nunca modificar.** |

---

## 2. Guías Automáticas para Agentes IA (Antigravity, Codex y Claude Code)

El proyecto cuenta con archivos de instrucciones que cada herramienta lee automáticamente:

| Herramienta IA | Archivos que lee automáticamente | Cómo invocar skills de OpenSpec |
| :--- | :--- | :--- |
| **Antigravity** | `AGENTS.md`, `frontend/AGENTS.md`, `backend/AGENTS.md` | `/openspec-apply-change`, `/openspec-explore`, `/openspec-update-change`, `/openspec-propose` |
| **Codex** (CLI / IDE / Desktop) | `AGENTS.md`, `frontend/AGENTS.md`, `backend/AGENTS.md` | `$openspec-apply-change`, `$openspec-explore`, `$openspec-update-change`, `$openspec-propose` |
| **Claude Code** | `CLAUDE.md` (en la raíz, enlazado a `AGENTS.md`, `frontend/AGENTS.md` y `backend/AGENTS.md`) | Leer y seguir los skills en `.agents/skills/openspec*/SKILL.md` |

> **Regla de oro al pedir una tarea a tu agente IA:** indica siempre en tu prompt qué módulo te corresponde (por ejemplo: *"Trabaja únicamente en el módulo `empresa`"*). Así el agente respetará tus límites de carpeta y evitará conflictos con los otros 3 integrantes.

---

## 3. Flujo de Git para el Equipo de 4 Personas

1. Mantener `main` siempre limpio y compilando (`flutter analyze`, `flutter test` y `pytest`).
2. Antes de iniciar una tarea, actualizar `main` y crear una rama nueva con el prefijo de tu módulo:
   ```bash
   git checkout main
   git pull origin main
   git checkout -b feat/empresa-mi-cambio
   ```
   *(Prefijos: `feat/empresa-*`, `feat/conductor-bus-*`, `feat/conductor-particular-*`, `feat/pasajero-*`.)*
3. Editar **únicamente** archivos dentro de tu módulo y agregar tus pantallas/subrutas dentro de tu propio archivo `rutas_<modulo>.dart` (sin tocar `enrutador_app.dart`).
4. Verificar pruebas antes de subir y abrir Pull Request hacia `main`.

---

## 4. Estructura del Backend (4 Microservicios Hexagonales FastAPI)

El backend ya está dividido en **4 microservicios independientes** con Arquitectura Hexagonal (`dominio/`, `aplicacion/`, `infraestructura/`, `pruebas/`) en `backend/servicios/`:

- `autenticacion_core/` (puerto `8001`): Auth multi-rol, empresas, Wompi (COP) y SuperAdmin.
- `flota_bus_gtfs/` (puerto `8002`): Flota de buses, GTFS-RT, OSRM/Valhalla y telemetría (routers separados para empresa, conductor de bus y pasajero).
- `viajes_particulares/` (puerto `8003`): Viajes particulares, mascotas con carnet y reservas con cupos atómicos.
- `reportes_chat_ia/` (puerto `8004`): Reportes colaborativos tipo Waze (`5 min / <= 30 m`) y Chat IA de transporte.

Consulta [backend/README.md](backend/README.md) y [backend/AGENTS.md](backend/AGENTS.md) para levantar los servicios o correr `pytest -v`.

---

## 5. Especificaciones del Proyecto (OpenSpec)

Todas las reglas de negocio y contratos están en `openspec/`:
- `openspec/config.yaml` — Reglas generales e idioma (todo el código y artefactos en español).
- **Cambios activos:**
  - `openspec/changes/01-arquitectura-core-y-auth/` — Core hexagonal, Auth multi-rol, Wompi, SuperAdmin.
  - `openspec/changes/02-modulo-bus-gtfs/` — Buses, GTFS/GTFS-RT, OSRM/Valhalla, alertas de voz.
- **Cambios archivados y sincronizados en `openspec/specs/`:**
  - `openspec/changes/archive/2026-12-18-03-modulo-particular/` — Viajes particulares, mascotas y cupos atómicos.
  - `openspec/changes/archive/2026-12-18-04-reportes-y-chat-ia/` — Reportes Waze y Chat IA.

### Resumen rápido de skills de OpenSpec

| Situación | Antigravity | Codex | Claude Code |
| :--- | :--- | :--- | :--- |
| Aplicar tareas de un cambio | `/openspec-apply-change <cambio>` | `$openspec-apply-change <cambio>` | Seguir `.agents/skills/openspec-apply-change/SKILL.md` |
| Explorar dudas antes de programar | `/openspec-explore` | `$openspec-explore` | Seguir `.agents/skills/openspec-explore/SKILL.md` |
| Actualizar diseño o requisito acordado | `/openspec-update-change` | `$openspec-update-change` | Seguir `.agents/skills/openspec-update-change/SKILL.md` |
| Proponer un cambio nuevo post-MVP | `/openspec-propose` | `$openspec-propose` | Seguir `.agents/skills/openspec-propose/SKILL.md` |
| Archivar un cambio completo (solo en `main` tras acuerdo del equipo) | `/openspec-archive-change <cambio>` | `$openspec-archive-change <cambio>` | Seguir `.agents/skills/openspec-archive-change/SKILL.md` |
