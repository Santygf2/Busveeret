# AGENTS.md — Instrucciones del Proyecto Busveeret (Codex y Antigravity)

Este archivo define las reglas operativas que **todos los agentes IA (Codex y Antigravity)** deben seguir automáticamente al trabajar en **Busveeret**.

## 1. Contexto General

- **Proyecto:** Busveeret — plataforma integral de movilidad en Colombia (moneda `COP`) que unifica:
  1. **Transporte Público Masivo (Buses urbanos e intermunicipales):** seguimiento GPS en vivo, GTFS/GTFS-RT, ETA con OSRM/Valhalla, alertas de voz pregrabadas y dashboard de flota para empresas.
  2. **Transporte Particular Compartido:** viajes `en_curso` y `programada`, mascotas registradas con carnet de vacunas y control atómico de cupos.
  3. **Inteligencia Operativa y Asistencia:** reportes colaborativos tipo Waze validados contra GPS (`5 min` / `<= 30 m` Haversine) y Chat IA acotado estrictamente a transporte.
- **Metodología:** Spec-Driven Development con **OpenSpec** (`openspec/`).
- **Idioma obligatorio:** todo el código fuente (clases, funciones, variables, modelos, endpoints y comentarios) y todos los artefactos de OpenSpec se escriben en **español** (manteniendo solo nombres estándar de archivos/carpetas de OpenSpec en inglés).

## 2. Propiedad Estricta de Carpetas (Trabajo en Paralelo)

El equipo trabaja en paralelo para evitar conflictos de `git merge`:

| Carpeta | Responsable | Regla estricta para Codex y Antigravity |
| :--- | :--- | :--- |
| `backend/` | **Backend** (FastAPI Hexagonal — Codex / Antigravity) | Editar **únicamente** desde tareas de Backend. Ver también `backend/AGENTS.md`. |
| `frontend/` | **Frontend** (Flutter multiplataforma — otra integrante) | **PROHIBIDO crear, modificar o borrar archivos aquí** cuando trabajes en Backend. |
| `openspec/` | **Compartida (Fuente única de verdad)** | Leer siempre antes de programar. Solo editar si se acuerda un cambio de especificación o para marcar `- [x]` en tareas de tu propia capa. |
| `aplicaciones/` | **Solo lectura (Referencia)** | Proyectos base `BusVeeret` (Android) y `BusVeeret-iOS` (iOS) para ingeniería inversa. **Nunca modificar.** |

## 3. Reglas Obligatorias de OpenSpec (Antigravity y Codex)

Los skills de OpenSpec están instalados a nivel de proyecto en `.agents/skills/`:
- En **Codex** (CLI / IDE): invoca con `$openspec-apply-change`, `$openspec-explore`, `$openspec-update-change`, `$openspec-propose`, `$openspec-sync-specs`, `$openspec-archive-change` (o desde el panel **Skills** en Codex Desktop).
- En **Antigravity**: invoca con `/openspec-apply-change`, `/openspec-explore`, `/openspec-update-change`, `/openspec-propose`, `/openspec-sync-specs`, `/openspec-archive-change`.

Reglas obligatorias:
1. Antes de implementar o modificar cualquier módulo, lee `openspec/config.yaml` y los artefactos del cambio correspondiente en `openspec/changes/<cambio>/` (`proposal.md`, `specs/`, `design.md`, `tasks.md`).
2. **Cambios activos del MVP:**
   - `01-arquitectura-core-y-auth` → `backend/servicios/autenticacion_core/` (puerto `8001`)
   - `02-modulo-bus-gtfs` → `backend/servicios/flota_bus_gtfs/` (puerto `8002`)
   - `03-modulo-particular` → `backend/servicios/viajes_particulares/` (puerto `8003`)
   - `04-reportes-y-chat-ia` → `backend/servicios/reportes_chat_ia/` (puerto `8004`)
3. **Alcance de tareas:** Backend solo implementa y marca `- [x]` en capas de **Dominio, Aplicación, Infraestructura y Verificación**. La capa 4 (`Flutter UI`) pertenece exclusivamente a Frontend.
4. **Prohibido archivar cambios por cuenta propia:** NO ejecutar `openspec-archive-change` hasta que **Backend y Frontend** hayan completado todas sus tareas y estén integrados en `main`.
5. **Fuera del MVP (no implementar sin cambio aprobado):** pago digital del pasaje dentro de la app (pasajeros pagan en efectivo/acuerdo directo), portal web separado, módulo independiente de mascotas (escuelas/spas), paquetes, red social/reels, empleo y moderación manual de reportes Waze por SuperAdmin.

## 4. Referencia Rápida

- Reglas detalladas de Backend, arquitectura, comandos Linux, PostgreSQL/PostGIS y Redis y checklist de verificación: **[backend/AGENTS.md](backend/AGENTS.md)**.
- Guía general del equipo: **[README.md](README.md)**.
