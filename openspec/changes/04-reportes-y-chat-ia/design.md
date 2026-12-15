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
   - **Guardrail en dos capas:** clasificación/prompt de sistema estricto en el dominio + validación de contexto GTFS/paradas reales obtenidas de MongoDB (para evitar alucinaciones de rutas inexistentes).
   - **Adaptadores:** `AdaptadorGemini` (inicial, reutilizando lógica de `aplicaciones/`) y futuro `AdaptadorOllama` (Qwen/Llama self-hosted).

## Risks / Trade-offs

- **Deriva GPS (GPS drift) estando el bus detenido:** El GPS puede oscilar 5–15 m estando quieto -> *Mitigación:* el radio de 30 m absorbe la deriva normal urbana sin generar falsos descartes.
- **Costos de tokens en Gemini si hay abuso:** *Mitigación:* rate limiting por usuario en Redis (ej. máximo N mensajes por minuto) + respuestas cortas acotadas.
