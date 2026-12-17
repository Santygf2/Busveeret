# Busveeret — Guía de Estructura y Trabajo en Equipo

Este repositorio utiliza **Spec-Driven Development (OpenSpec)** y está dividido por responsabilidades para que el equipo (y sus asistentes de IA: **Antigravity** y **Codex**) pueda trabajar en paralelo **sin conflictos al hacer `git merge`**.

---

## 1. Propiedad de Carpetas (Regla estricta para humanos y agentes IA)

| Carpeta | Responsable | Regla de acceso |
| :--- | :--- | :--- |
| `backend/` | **Backend (Arquitectura Hexagonal + FastAPI)** | Solo editar desde el flujo de Backend. **Frontend NO debe crear ni modificar archivos aquí.** |
| `frontend/` | **Frontend (App multiplataforma Flutter)** | Solo editar desde el flujo de Frontend. **Backend NO debe crear ni modificar archivos aquí.** |
| `openspec/` | **Compartida (Especificaciones OpenSpec)** | Fuente única de verdad. Solo modificar si se acuerda un cambio de especificación. |
| `aplicaciones/` | **Solo lectura (Referencia local)** | Proyectos base (`BusVeeret` y `BusVeeret-iOS`) para ingeniería inversa. **No modificar.** Están en `.gitignore`: cada integrante puede clonarlos localmente dentro de `aplicaciones/` si desea usarlos de muestra. |

> **Nota para Antigravity, Codex y asistentes de IA:**
> - Lee siempre `AGENTS.md` en la raíz (y `backend/AGENTS.md` si trabajas en el backend).
> - Si estás trabajando en el **Frontend (Flutter)**, trabaja **exclusivamente dentro de `frontend/`**. Lee `openspec/` y los contratos OpenAPI/Swagger de `backend/` como referencia, pero **no modifiques** archivos en `backend/` ni en `aplicaciones/`.
> - Si estás trabajando en el **Backend (FastAPI)**, trabaja **exclusivamente dentro de `backend/`**. Lee `openspec/` y `aplicaciones/` como referencia, pero **no modifiques** archivos en `frontend/` ni en `aplicaciones/`.

---

## 2. Flujo de Git recomendado

1. Mantener `main` limpio y funcional.
2. Trabajar en ramas separadas por área:
   - **Backend:** `feat/backend-core`, `feat/backend-bus-gtfs`, etc.
   - **Frontend:** `feat/flutter-base`, `feat/flutter-auth`, etc.
3. Antes de empezar, hacer `git pull origin main`.
4. Al terminar un módulo, hacer merge hacia `main` (idealmente vía Pull Request).

---

## 3. Especificaciones del proyecto (OpenSpec)

Todas las reglas de negocio, arquitectura, diseños y tareas están en `openspec/`:
- `openspec/config.yaml` — Reglas generales e idioma (código y specs en español).
- `openspec/changes/01-arquitectura-core-y-auth/` — Core hexagonal, Auth multi-rol, Wompi, SuperAdmin.
- `openspec/changes/02-modulo-bus-gtfs/` — Buses, GTFS/GTFS-RT, OSRM/Valhalla, alertas de voz.
- `openspec/changes/03-modulo-particular/` — Viajes particulares, alternancia de perfil, mascotas con carnet, cupos atómicos.
- `openspec/changes/04-reportes-y-chat-ia/` — Reportes Waze (5 min / <= 30 m) y Chat IA detrás de puerto hexagonal.

Dentro de cada cambio encontrarás 4 piezas:
- `proposal.md` — Alcance (qué entra y qué queda fuera).
- `specs/` — Requisitos y escenarios de negocio que debe cumplir el sistema.
- `design.md` — Arquitectura técnica, puertos y modelos.
- `tasks.md` — Checklist de tareas divididas por capas (Dominio, Aplicación, Infraestructura, Flutter UI, Verificación).

---

## 4. Guía de OpenSpec para el equipo, Antigravity y Codex

Los skills de OpenSpec están instalados a nivel de proyecto en `.agents/skills/`, compatibles tanto con **Antigravity** (`/openspec-*`) como con **Codex** (`$openspec-*` en CLI/IDE o desde el menú **Skills** en Codex Desktop). Además, **Codex** lee automáticamente `AGENTS.md` y `backend/AGENTS.md`.

> **Reglas obligatorias para Antigravity y Codex (Backend y Frontend):**
> 1. **Al iniciar cualquier módulo:** carga el skill `openspec-apply-change` (o sigue `openspec/changes/<nombre-del-cambio>/`) y lee `proposal.md`, `specs/`, `design.md` y `tasks.md` antes de escribir código.
> 2. **Respeta tu alcance:**
>    - **Backend** implementa únicamente las capas de **Dominio, Aplicación, Infraestructura y Verificación** dentro de `backend/`.
>    - **Frontend** implementa únicamente la capa de **Flutter UI** dentro de `frontend/` (revisando primero `aplicaciones/` como referencia visual/funcional).
> 3. **Al completar una tarea:** marca `- [x]` en `tasks.md` **únicamente en las tareas de tu propia capa**.
> 4. **Si cambia una decisión técnica o requisito:** usa el skill `openspec-update-change` para actualizar los `.md` del cambio antes de seguir.
> 5. **No archives el cambio por tu cuenta:** el skill `openspec-archive-change` solo se ejecuta en `main` cuando **tanto Backend como Frontend** hayan completado todas sus tareas y pasado verificación.

### Resumen rápido de cuándo usar cada comando/skill de OpenSpec

| Situación | Antigravity | Codex (CLI / IDE / App) | Quién lo usa |
| :--- | :--- | :--- | :--- |
| Empezar a programar un módulo (`01`, `02`, `03`, `04`) | `/openspec-apply-change <cambio>` | `$openspec-apply-change <cambio>` | Backend (capas 1, 2, 3, 5) y Frontend (capa 4) |
| Dudas o análisis antes de tocar código | `/openspec-explore` | `$openspec-explore` | Cualquiera de los dos |
| Cambió un requisito o diseño durante el desarrollo | `/openspec-update-change` | `$openspec-update-change` | Quien proponga el ajuste (coordinando antes) |
| Terminaron Backend + Frontend de un cambio y ya está en `main` | `/openspec-archive-change <cambio>` | `$openspec-archive-change <cambio>` | Uno de los dos en `main` tras el merge |
| Crear una funcionalidad nueva fuera de los 4 cambios actuales | `/openspec-propose` | `$openspec-propose` | Cuando se acuerde un nuevo módulo post-MVP |

