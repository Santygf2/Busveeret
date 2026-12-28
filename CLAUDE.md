# CLAUDE.md — Instrucciones para Claude Code en Busveeret

> Este archivo es leído automáticamente por **Claude Code**. Comparte las mismas reglas de `AGENTS.md` (usado por **Antigravity** y **Codex**) para garantizar trabajo en paralelo sin conflictos entre los **4 integrantes del equipo**.

## 1. Reglas Críticas Antes de Editar Código

1. **Idioma obligatorio:** todo el código fuente (clases, funciones, variables, modelos, endpoints, comentarios y pruebas) debe escribirse en **español**.
2. **Respeta estrictamente el módulo asignado:** en este proyecto trabajan **4 personas en paralelo**, una por cada módulo:
   - **`empresa` (Alejandro Moreno / `@jmorenoyepes-ai`)** *(listo en `main` `94cff7b`)* → `frontend/lib/modulos/empresa/` + `frontend/test/modulos/empresa/` (y en backend: `autenticacion_core` empresas + `flota_bus_gtfs` flota empresa).
   - **`conductor_bus` (Marlon Palacios / `@marlon777-design`)** → `frontend/lib/modulos/conductor_bus/` + `frontend/test/modulos/conductor_bus/` (y en backend: `flota_bus_gtfs` conductor bus).
   - **`conductor_particular` (Santiago Grajales / `@Santygf2`)** → `frontend/lib/modulos/conductor_particular/` + `frontend/test/modulos/conductor_particular/` (y en backend: `viajes_particulares` rutas particulares).
   - **`pasajero` (Keren Becerra / `@kerenacademico`)** → `frontend/lib/modulos/pasajero/` + `frontend/test/modulos/pasajero/` (y en backend: `flota_bus_gtfs` pasajero + `viajes_particulares` mascotas/reservas + `reportes_chat_ia`).
3. **Cero conflictos de merge:**
   - **NO modifiques** carpetas de los otros 3 módulos.
   - Si agregas pantallas o subrutas en Flutter, regístralas dentro del archivo `rutas_<modulo>.dart` de tu módulo — **NO modifiques `frontend/lib/app/rutas/enrutador_app.dart`** salvo acuerdo del equipo.
   - **NO modifiques** la zona compartida (`auth` base en `autenticacion_core`, `superadmin`, `frontend/lib/nucleo/`, `frontend/lib/app/`, `backend/compartido/`, `backend/migraciones/` ni `backend/docker-compose.yml`) sin PR coordinado y confirmación explícita del usuario.
   - **NUNCA modifiques** archivos dentro de `aplicaciones/` (es referencia de solo lectura).
4. **Si el usuario no especificó su módulo**, pregúntale en cuál de los 4 módulos (`empresa`, `conductor_bus`, `conductor_particular` o `pasajero`) está trabajando antes de editar archivos compartidos.

## 2. Documentación y Skills del Proyecto

Antes de programar, lee los archivos relevantes:
- Reglas globales del equipo: `AGENTS.md` y `README.md`.
- Si trabajas en Flutter (`frontend/`): lee `frontend/AGENTS.md` y `.agents/skills/frontend-design/SKILL.md`.
- Si trabajas en FastAPI (`backend/`): lee `backend/AGENTS.md` y `backend/README.md`.
- Especificaciones OpenSpec: lee `openspec/config.yaml`, `openspec/specs/` y `openspec/changes/`.
- Skills de OpenSpec disponibles en `.agents/skills/openspec*/SKILL.md`.

## 3. Verificación Obligatoria Antes de Terminar

- **Frontend (desde `frontend/`):**
  ```bash
  flutter analyze
  flutter test
  ```
- **Backend (desde `backend/`):**
  ```bash
  pytest -v
  ```
- No ejecutes `openspec-archive-change` ni hagas `git push --force` sin confirmación explícita del usuario.
