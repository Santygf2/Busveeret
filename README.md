# Busveeret — Guía de Estructura y Trabajo en Equipo

Este repositorio utiliza **Spec-Driven Development (OpenSpec)** y está dividido por responsabilidades para que el equipo (y sus asistentes de IA / Antigravity) pueda trabajar en paralelo **sin conflictos al hacer `git merge`**.

---

## 1. Propiedad de Carpetas (Regla estricta para humanos y agentes IA)

| Carpeta | Responsable | Regla de acceso |
| :--- | :--- | :--- |
| `backend/` | **Backend (Arquitectura Hexagonal + FastAPI)** | Solo editar desde el flujo de Backend. **Frontend NO debe crear ni modificar archivos aquí.** |
| `frontend/` | **Frontend (App multiplataforma Flutter)** | Solo editar desde el flujo de Frontend. **Backend NO debe crear ni modificar archivos aquí.** |
| `openspec/` | **Compartida (Especificaciones OpenSpec)** | Fuente única de verdad. Solo modificar si se acuerda un cambio de especificación. |
| `aplicaciones/` | **Solo lectura (Referencia)** | Proyectos base (`BusVeeret` y `BusVeeret-iOS`) para ingeniería inversa. **No modificar.** |

> **Nota para Antigravity / asistentes de IA:**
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
