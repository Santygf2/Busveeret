# Proposal: Reportes Colaborativos Tipo Waze y Chat de IA de Transporte

## Why

Los pasajeros y conductores necesitan enterarse en tiempo real de choques, trancones fuertes o fallas en los buses para tomar mejores decisiones, pero los reportes abiertos se prestan para falsas alarmas si no existe validación física. Además, los usuarios requieren un asistente conversacional que responda dudas puntuales sobre rutas y dónde abordar el bus más cercano sin salirse del dominio de transporte.

## What Changes

- Implementar **Reportes Colaborativos (Pasajero)** estilo Waze (choque, falla en el bus, bus parado) con **validación espacio-temporal**: el reporte solo se activa y se vuelve visible para los demás usuarios cuando se verifica que el bus ha permanecido **5 minutos en un radio máximo de 30 metros**.
- Implementar **Reportes de Anomalías (Conductor de Bus)**: trancón fuerte, accidente y fallas en el vehículo visibles en tiempo real para la empresa y pasajeros afectados.
- Implementar **Chat de IA de Transporte**: asistente conversacional enfocado exclusivamente en transporte (dónde tomar el bus, estación/parada más cercana, rutas hacia un destino), con rechazo estricto de temas ajenos, diseñado tras un **puerto hexagonal** (adaptador actual con Gemini y preparado para migrar a LLM Open Source self-hosted).

### Alcance y Exclusiones
- **En alcance:** Validación 5 min / 30 m de reportes de bus, anomalías de conductor y Chat IA restringido a transporte.
- **Fuera de alcance:** RAG de videos para Red Social, optimización de rutas de Paquetes y moderación de ofertas de Empleo.

## Capabilities

### New Capabilities
- `reportes-incidentes-waze`: Recepción, validación espacio-temporal (5 min / 30 m) y difusión en tiempo real de incidentes de bus y anomalías de conductor.
- `asistente-ia-transporte`: Asistente conversacional acotado a consultas de transporte público y rutas mediante puerto hexagonal de LLM.

### Modified Capabilities
<!-- Sin capacidades previas -->

## Impact

- Integra historial reciente de posiciones GPS en Redis/MongoDB para evaluar la regla de permanencia (5 min / 30 m).
- Define puerto `PuertoAsistenteIA` para desacoplar el adaptador de Gemini del resto del sistema y facilitar el cambio futuro a Ollama/vLLM sin costo por token.
