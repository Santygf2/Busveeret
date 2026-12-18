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
   - Las rutas y paradas creadas por la empresa en Supabase (PostgreSQL + PostGIS) se proyectan al formato GTFS estático (para interoperabilidad y consultas del Chat IA).
   - El cálculo de ETA entre la posición actual del bus y el punto de abordaje del pasajero consulta **OSRM/Valhalla** considerando la geometría de la ruta (o desvío activo). El adaptador OSRM limita la búsqueda de vía a 300 m por punto. Si el motor no encuentra una vía cercana o no responde, usa el cálculo geodésico cuando está habilitado. El extracto local probado cubre una zona de Cali. La cobertura del piloto depende del grafo desplegado.
3. **Modelo relacional e índices en Supabase (PostgreSQL + PostGIS):** todas las claves usan `UUID`; las consultas de cercanía usan `ST_DWithin` sobre columnas `geography` con índices GIST. La conversión entre PostGIS y GeoJSON con SRID 4326 vive exclusivamente en `infraestructura/`; GeoJSON conserva el orden `[longitud, latitud]` y los contratos HTTP/WebSocket no cambian.
   - `conductores_bus`: `id`, `empresa_id`, `cedula`, `nombre`, `activo`; restricción única compuesta `(empresa_id, cedula)`. Sus turnos se representan en `turnos` con FK al conductor.
   - `rutas_bus`: `id`, `empresa_id`, `nombre`, `tarifa_cop`, `geometria geography(LineString, 4326)`, `usa_paradas`, `duracion_estimada_min`, `desvio_activo`; índice GIST en `geometria`.
   - `paradas_bus`: `id`, `ruta_id`, atributos de parada y `ubicacion geography(Point, 4326)`; FK e índice GIST. Permite paradas opcionales por ruta.
   - `viajes_bus_activos`: `id`, `ruta_id`, `empresa_id`, `conductor_id`, `ubicacion_actual geography(Point, 4326)`, `estado`, `iniciado_en`, `fin_turno_en`; FKs e índice GIST en ubicación.
4. **Alertas de voz pregrabadas (5, 3 y 1 min):**
   - Los audios pregrabados se empaquetan como assets locales en Flutter (`5_min.mp3`, `3_min.mp3`, `1_min.mp3`) para respuesta instantánea y cero costo TTS, disparados por umbrales de ETA con control de deduplicación por `viaje_bus_id`.

## Risks / Trade-offs

- **Consumo de batería/datos en el teléfono del conductor:** *Mitigación:* frecuencia adaptativa de GPS (3–5 s en movimiento, 15 s detenido) y servicio foreground en Android/iOS.
- **App en segundo plano para alertas de voz del pasajero:** *Mitigación:* usar notificaciones locales con audio/canal de alta prioridad en Flutter cuando la app no está en primer plano.
- **Uso de Transaction Pooler de Supabase:** desactivar la caché de sentencias (`statement_cache_size=0`) en el adaptador `asyncpg` al usar el puerto 6543; Redis Pub/Sub y los mensajes WebSocket permanecen sin cambios.
