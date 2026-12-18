# Design: Reportes Colaborativos (5 min / 30 m) y Chat IA Hexagonal

## Context

Este cambio añade inteligencia operativa al ecosistema Busveeret: reportes confiables anti-spam para evitar falsas alarmas de pasajeros y un asistente de IA acotado al dominio de transporte que hoy usa Gemini (ya existente en los repos previos en `aplicaciones/`) pero debe quedar desacoplado para migrar a un modelo Open Source sin costo por token.

## Goals / Non-Goals

**Goals:**
- Validar objetivamente los reportes de pasajeros contra la telemetría real del bus (5 minutos en <= 30 metros).
- Extraer la lógica actual de Gemini de `aplicaciones/BusVeeret-iOS` / `BusVeeret` y encapsularla en un puerto hexagonal limpio (`PuertoAsistenteIA`).

**Non-Goals:**
- RAG de videos de Red Social (fase posterior).
- Moderación manual de reportes por SuperAdmin.

## Decisions

1. **Evaluación espacio-temporal (5 min / 30 m) en Redis + Worker:**
   - El servicio de telemetría mantiene en Redis una ventana deslizante de las últimas posiciones del bus (`posiciones:{viaje_bus_id}`, TTL 10 min).
   - Al recibir un reporte de pasajero (`choque`, `falla_bus`, `bus_parado`):
     - Se verifica retrospectivamente si el bus ya lleva >= 5 min dentro de un radio <= 30 m (distancia Haversine). Si es así, pasa a `activo` de inmediato.
     - Si aún no cumple los 5 min, queda `pendiente_validacion` y una tarea asíncrona evalúa en los siguientes minutos; si el bus se desplaza > 30 m del punto de anclaje, se marca `descartado`.
   - Los reportes activos se difunden por Redis Pub/Sub al canal `ruta:{ruta_id}` y expiran automáticamente cuando el bus reanuda marcha > 100 m o finaliza el viaje.
2. **Puerto Hexagonal para el Asistente de IA:**
   - `PuertoAsistenteIA`: método `responder_consulta(mensaje, ubicacion_usuario, contexto_rutas_gtfs) -> RespuestaAsistente`.
   - **Guardrail en dos capas:** clasificación/prompt de sistema estricto en el dominio + validación de contexto GTFS/paradas reales obtenidas de Supabase (PostgreSQL + PostGIS) para evitar alucinaciones de rutas inexistentes.
   - **Adaptadores:** `AdaptadorGemini` (inicial, reutilizando lógica de `aplicaciones/`) y `AdaptadorOllamaOpenSource`, seleccionables por `IA_PROVEEDOR`. Si Gemini no tiene clave o falla, el adaptador responde con el contexto local de rutas. Una respuesta de respaldo no confirma acceso al proveedor externo.
3. **Persistencia relacional en Supabase (PostgreSQL + PostGIS):**
   - `reportes_incidentes`: `id UUID`, `ruta_id UUID`, `viaje_bus_id UUID`, `usuario_id UUID`, tipo, estado, fechas de creación/validación y `ubicacion geography(Point, 4326)`, con FK e índices para ruta/estado/fecha y GIST para ubicación.
   - El repositorio consulta `rutas_bus` del módulo de flota para construir contexto real de rutas y paradas; no duplica esas tablas. La búsqueda espacial usa PostGIS.
   - Los adaptadores de `infraestructura/` convierten con `ST_GeomFromGeoJSON` y `ST_AsGeoJSON` (SRID 4326), serializan UUID como `str` y mantienen el GeoJSON `[longitud, latitud]` y los contratos HTTP/WebSocket actuales.
   - Redis conserva sin cambios la ventana deslizante GPS, Pub/Sub y el rate limiting; PostgreSQL guarda reportes y su estado durable.

## Risks / Trade-offs

- **Deriva GPS (GPS drift) estando el bus detenido:** El GPS puede oscilar 5–15 m estando quieto -> *Mitigación:* el radio de 30 m absorbe la deriva normal urbana sin generar falsos descartes.
- **Costos de tokens en Gemini si hay abuso:** *Mitigación:* rate limiting por usuario en Redis (ej. máximo N mensajes por minuto) + respuestas cortas acotadas.
