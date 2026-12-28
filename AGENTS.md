# AGENTS.md — Instrucciones del Proyecto Busveeret (Antigravity, Codex y Claude Code)

Este archivo define las reglas operativas que **todos los agentes IA (Antigravity, Codex y Claude Code)** deben seguir automáticamente al trabajar en **Busveeret**. *(Para Claude Code, ver también `CLAUDE.md` en la raíz.)*

## 1. Contexto General

- **Proyecto:** Busveeret — plataforma integral de movilidad en Colombia (moneda `COP`) que unifica:
  1. **Transporte Público Masivo (Buses urbanos e intermunicipales):** seguimiento GPS en vivo, GTFS/GTFS-RT, ETA con OSRM/Valhalla, alertas de voz pregrabadas y dashboard de flota para empresas.
  2. **Transporte Particular Compartido:** viajes `en_curso` y `programada`, mascotas registradas con carnet de vacunas y control atómico de cupos.
  3. **Inteligencia Operativa y Asistencia:** reportes colaborativos tipo Waze validados contra GPS (`5 min` / `<= 30 m` Haversine) y Chat IA acotado estrictamente a transporte.
- **Metodología:** Spec-Driven Development con **OpenSpec** (`openspec/`).
- **Idioma obligatorio:** todo el código fuente (clases, funciones, variables, modelos, endpoints y comentarios) y todos los artefactos de OpenSpec se escriben en **español** (manteniendo solo nombres estándar de archivos/carpetas de OpenSpec en inglés).

## 2. Propiedad Estricta por Módulo (Equipo de 4 Integrantes en Paralelo)

El equipo está dividido en **4 integrantes**, cada uno dueño de **un solo módulo** para evitar conflictos de `git merge`. **PROHIBIDO modificar archivos fuera del módulo asignado a la tarea actual** salvo coordinación explícita del usuario.

| Módulo asignado | Responsable | Carpeta exclusiva en Frontend (`frontend/`) | Pruebas Frontend | Archivos de su rol en Backend (`backend/servicios/`) |
| :--- | :--- | :--- | :--- | :--- |
| **Empresa** *(listo en `main` `94cff7b`)* | **Alejandro Moreno** | `frontend/lib/modulos/empresa/` *(incluye `rutas_empresa.dart`)* | `frontend/test/modulos/empresa/` | `autenticacion_core` (`casos_uso_empresas.py`, `routers/empresas.py`) y `flota_bus_gtfs` (`casos_uso_flota.py`, `routers/flota_empresa.py`) |
| **Conductor Bus** | **Marlon Palacios** | `frontend/lib/modulos/conductor_bus/` *(incluye `rutas_conductor_bus.dart`)* | `frontend/test/modulos/conductor_bus/` | `flota_bus_gtfs` (`casos_uso_conductor.py`, `routers/conductor_bus.py`) |
| **Conductor Particular** | **Santiago Grajales** | `frontend/lib/modulos/conductor_particular/` *(incluye `rutas_conductor_particular.dart`)* | `frontend/test/modulos/conductor_particular/` | `viajes_particulares` (`aplicacion/rutas_particulares.py`, `infraestructura/rutas_particulares.py`) |
| **Pasajero** | **Keren Becerra** | `frontend/lib/modulos/pasajero/` *(incluye `rutas_pasajero.dart`)* | `frontend/test/modulos/pasajero/` | `flota_bus_gtfs` (`casos_uso_pasajero.py`, `routers/pasajero_buses.py`), `viajes_particulares` (`mascotas.py`, `reservas_particulares.py`, `rutas_mascotas.py`, `rutas_reservas.py`) y `reportes_chat_ia` |

### Zonas Compartidas y Restringidas (NO editar sin acuerdo explícito)

| Carpeta | Regla estricta para Antigravity, Codex y Claude Code |
| :--- | :--- |
| `frontend/lib/nucleo/`, `frontend/lib/app/` | Código compartido (tema, widgets base, red, `enrutador_app.dart`). Para agregar pantallas/subrutas de un módulo, editar únicamente `rutas_<modulo>.dart` dentro de la carpeta del módulo. |
| `frontend/lib/modulos/autenticacion/`, `flota_bus/`, `particulares/`, `reportes_ia/`, `superadmin/` | Repositorios, modelos compartidos, mapa OSM y pantallas transversales. Solo lectura salvo cambio coordinado. |
| `backend/compartido/`, `backend/migraciones/`, `backend/docker-compose.yml`, `auth` base y `superadmin` | **Zona compartida:** infraestructura común, `autenticacion_core` (auth base y superadmin) y los 4 puertos (`8001–8004`). No romper contratos OpenAPI ni cambiar puertos sin PR coordinado. |
| `openspec/` | Fuente única de verdad. Leer siempre antes de programar; solo editar si se acuerda un cambio de especificación o al marcar `- [x]` en tareas propias. |
| `aplicaciones/` | Proyectos base `BusVeeret` (Android) y `BusVeeret-iOS` (iOS) para ingeniería inversa. **Solo lectura. Nunca modificar.** |

## 3. Reglas Obligatorias de OpenSpec (Antigravity, Codex y Claude Code)

Los skills de OpenSpec están instalados a nivel de proyecto en `.agents/skills/`:
- En **Antigravity**: `/openspec-apply-change`, `/openspec-explore`, `/openspec-update-change`, `/openspec-propose`, `/openspec-sync-specs`, `/openspec-archive-change`.
- En **Codex** (CLI / IDE / Desktop): `$openspec-apply-change`, `$openspec-explore`, `$openspec-update-change`, `$openspec-propose`, `$openspec-sync-specs`, `$openspec-archive-change`.
- En **Claude Code**: leer `CLAUDE.md` y seguir el archivo `SKILL.md` correspondiente dentro de `.agents/skills/openspec*/`.

Reglas obligatorias:
1. Antes de implementar o modificar cualquier módulo, lee `openspec/config.yaml` y los artefactos correspondientes en `openspec/specs/` o `openspec/changes/<cambio>/`.
2. **Microservicios del Backend:**
   - `01-arquitectura-core-y-auth` → `backend/servicios/autenticacion_core/` (puerto `8001`)
   - `02-modulo-bus-gtfs` → `backend/servicios/flota_bus_gtfs/` (puerto `8002`)
   - `03-modulo-particular` *(archivado en `openspec/changes/archive/`)* → `backend/servicios/viajes_particulares/` (puerto `8003`)
   - `04-reportes-y-chat-ia` *(archivado en `openspec/changes/archive/`)* → `backend/servicios/reportes_chat_ia/` (puerto `8004`)
3. **Prohibido archivar cambios por cuenta propia:** NO ejecutar `openspec-archive-change` hasta que el equipo acuerde que el cambio está 100 % completado e integrado en `main`.
4. **Fuera del MVP (no implementar sin cambio aprobado):** pago digital del pasaje dentro de la app (pasajeros pagan en efectivo/acuerdo directo), portal web separado, módulo independiente de mascotas (escuelas/spas), paquetes, red social/reels, empleo y moderación manual de reportes Waze por SuperAdmin.

## 4. Referencia Rápida

- Reglas detalladas de Frontend (estructura de los 4 módulos Flutter y verificación): **[frontend/AGENTS.md](frontend/AGENTS.md)**.
- Reglas detalladas de Backend (arquitectura hexagonal, PostgreSQL/PostGIS, Redis y `pytest`): **[backend/AGENTS.md](backend/AGENTS.md)**.
- Instrucciones dedicadas para Claude Code: **[CLAUDE.md](CLAUDE.md)**.
- Guía general del equipo: **[README.md](README.md)**.
