# Design: Módulo Bus (GTFS Estático/RT, MapLibre GL y Tiempo Real)

## Context

Este módulo materializa el flujo principal de transporte público masivo en Busveeret, apoyándose en el estándar **GTFS estático** (rutas, paradas, horarios) y **GTFS-Realtime** (posiciones de vehículos), visualizados sobre **OpenStreetMap + MapLibre GL** en Flutter sin costos de APIs propietarias. Se debe inspeccionar `aplicaciones/BusVeeret-iOS` y `aplicaciones/BusVeeret` para aprovechar lógica de UI y modelos previos.

## Goals / Non-Goals

**Goals:**
- Baja latencia (< 2 s) en la propagación de ubicación de buses hacia pasajeros y dashboard de empresa.
- Cálculo de ETA preciso usando motor de ruteo Open Source (OSRM o Valhalla) self-hosted.
- Cumplimiento estricto de la ventana de horario del conductor (margen 10 min y validación de finalización).

**Non-Goals:**
- Cobro electrónico del pasaje dentro de la app (el pasajero paga en efectivo).
- Reportes tipo Waze y Chat de IA (definidos en el cambio `04-reportes-y-chat-ia`).

## Decisions

1. **Microservicio de Flota y Telemetría (FastAPI + Redis Pub/Sub + WebSockets):**
   - Los conductores envían ubicación vía WebSocket (o HTTP fallback cada 3-5 s).
   - Redis Pub/Sub distribuye las actualizaciones por canal `ruta:{ruta_id}` y `empresa:{empresa_id}` hacia los pasajeros y administradores conectados.
2. **Estándar GTFS + Motor de Ruteo Open Source:**
   - Las rutas y paradas creadas por la empresa en MongoDB se proyectan al formato GTFS estático (para interoperabilidad y consultas del Chat IA).
   - El cálculo de ETA entre la posición actual del bus y el punto de abordaje del pasajero consulta **OSRM/Valhalla** considerando la geometría de la ruta (o desvío activo).
3. **Colecciones MongoDB e Índices:**
   - `conductores_bus`: `_id`, `empresa_id`, `cedula` (índice compuesto único con `empresa_id`), `nombre`, `horarios_turno`, `activo`.
   - `rutas_bus`: `_id`, `empresa_id`, `nombre`, `tarifa_cop`, `geometria` (`2dsphere`), `usa_paradas`, `paradas` (GeoJSON), `duracion_estimada_min`, `desvio_activo`.
   - `viajes_bus_activos`: `_id`, `ruta_id`, `empresa_id`, `conductor_id`, `ubicacion_actual` (`2dsphere`), `estado`, `iniciado_en`, `fin_turno_en`.
4. **Alertas de voz pregrabadas (5, 3 y 1 min):**
   - Los audios pregrabados se empaquetan como assets locales en Flutter (`5_min.mp3`, `3_min.mp3`, `1_min.mp3`) para respuesta instantánea y cero costo TTS, disparados por umbrales de ETA con control de deduplicación por `viaje_bus_id`.

## Risks / Trade-offs

- **Consumo de batería/datos en el teléfono del conductor:** *Mitigación:* frecuencia adaptativa de GPS (3–5 s en movimiento, 15 s detenido) y servicio foreground en Android/iOS.
- **App en segundo plano para alertas de voz del pasajero:** *Mitigación:* usar notificaciones locales con audio/canal de alta prioridad en Flutter cuando la app no está en primer plano.
