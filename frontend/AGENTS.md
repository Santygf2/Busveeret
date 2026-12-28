# frontend/AGENTS.md — Contexto y Reglas del Frontend Flutter (Antigravity, Codex y Claude Code)

> Si estás ejecutando **Antigravity**, **Codex** o **Claude Code** para trabajar en el frontend Flutter de **Busveeret**, sigue esta organización por módulos para que los **4 integrantes del equipo** trabajen en paralelo **sin conflictos de `git merge`**.

## 1. Separación por los 4 Módulos de Rol

Cada integrante trabaja **exclusivamente** dentro de su carpeta en `frontend/lib/modulos/<modulo>/` y sus pruebas en `frontend/test/modulos/<modulo>/`:

| Módulo | Responsable | Carpeta propia (`lib/modulos/`) | Archivo propio de rutas | Pantallas / piezas incluidas | Pruebas propias (`test/modulos/`) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Empresa** *(listo en `main` `94cff7b`)* | **Alejandro Moreno** | `lib/modulos/empresa/` | `rutas_empresa.dart` | Registro 3 pasos, pago Wompi con renovación acumulativa, panel de flota (`Mapa vivo`, `Conductores`, `Rutas`), pulso de rutas, pendientes, cobertura 24 h y desvíos (`datos/`, `dominio/`, `modelos/`, `presentacion/`, `desarrollo/`) | `test/modulos/empresa/` |
| **Conductor Bus** | **Marlon Palacios** | `lib/modulos/conductor_bus/` | `rutas_conductor_bus.dart` | Acceso cabina (`pantalla_acceso_conductor_bus.dart`) y vista activa en ruta (`pantalla_conductor_bus.dart`) | `test/modulos/conductor_bus/` |
| **Conductor Particular** | **Santiago Grajales** | `lib/modulos/conductor_particular/` | `rutas_conductor_particular.dart` | Carga de certificados (`pantalla_certificados_particular.dart`, `selector_archivo_certificado.dart`) y gestión de viajes (`pantalla_conductor_particular.dart`) | `test/modulos/conductor_particular/` |
| **Pasajero** | **Keren Becerra** | `lib/modulos/pasajero/` | `rutas_pasajero.dart` | Registro pasajero, cascarón de 5 pestañas, buses en vivo + motor de voz, viajes particulares, registro de mascotas, alertas Waze y Chat IA | `test/modulos/pasajero/` |

### Regla anti-conflictos para rutas y pantallas nuevas
- Agrega tus nuevas pantallas, widgets y controladores **dentro de tu carpeta de módulo** (`lib/modulos/<tu_modulo>/`).
- Declara tus nuevas rutas en `lib/modulos/<tu_modulo>/rutas_<tu_modulo>.dart`.
- **NO toques `lib/app/rutas/enrutador_app.dart`**: ese archivo solo ensambla `...rutasModuloPasajero()`, `...rutasModuloConductorBus()`, `...rutasModuloConductorParticular()` y `...rutasModuloEmpresa()`.
- Si necesitas una constante de ruta nueva exclusiva de tu módulo, puedes definirla en tu propio archivo `rutas_<tu_modulo>.dart` para no tocar `lib/app/rutas/rutas_app.dart`.

## 2. Carpetas Compartidas (NO Editar sin Coordinar)

Puedes **importar** libremente desde estas carpetas, pero **no las modifiques** sin avisar al resto del equipo:

- `lib/nucleo/`: `cliente_api.dart`, `configuracion_entorno.dart`, `validadores_formulario.dart`, `almacen_sesion.dart`, widgets reutilizables (`barra_navegacion_busveeret.dart`, `boton_accion_busveeret.dart`, `campo_entrada_busveeret.dart`, `logo_animado_busveeret.dart`, etc.).
- `lib/app/`: `aplicacion_busveeret.dart`, tema (`colores_busveeret.dart`, `tema_busveeret.dart`, `tipografia_busveeret.dart`), `rutas_app.dart` y `enrutador_app.dart`.
- `lib/modulos/autenticacion/`: bienvenida, acceso multi-rol general, panel usuario, `controlador_sesion.dart`, `repositorio_autenticacion.dart` y `modelos_autenticacion.dart`.
- `lib/modulos/flota_bus/`: infraestructura compartida entre Empresa, Conductor Bus y Pasajero (`repositorio_flota_bus.dart`, `modelos_flota_bus.dart`, `mapa_busveeret_osm.dart`).
- `lib/modulos/particulares/`: infraestructura compartida entre Conductor Particular y Pasajero (`repositorio_particulares.dart`, `modelos_particulares.dart`).
- `lib/modulos/reportes_ia/`: infraestructura compartida (`repositorio_reportes_ia.dart`, `modelos_reportes_ia.dart`).
- `lib/modulos/superadmin/`: panel administrativo transversal.
- `assets/` y `pubspec.yaml`: si agregas imágenes/videos propios, guárdalos en una subcarpeta con el nombre de tu módulo (por ejemplo `assets/imagenes/<modulo>/`) para evitar colisiones de nombres.

## 3. Verificación Obligatoria (desde `frontend/`)

```bash
flutter analyze
flutter test
```

## 4. Diseño y Convenciones

- Todo el código Dart (clases, widgets, métodos, variables, rutas y comentarios) debe estar en **español**.
- Antes de diseñar o rediseñar pantallas, leer `.agents/skills/frontend-design/SKILL.md`.
- Mantener la compatibilidad con el modo simulado (`ConfiguracionEntorno.usarModoSimulado`) para que las pruebas de widget funcionen sin levantar PostgreSQL ni Redis.
