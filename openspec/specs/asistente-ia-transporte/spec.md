# asistente-ia-transporte Specification

## Purpose

Responder consultas sobre transporte y sobre el uso de Busveeret con el contexto de rutas y paradas registradas.

## Requirements

### Requirement: Consultas exclusivamente sobre transporte
The system SHALL responder mediante el chat de IA únicamente preguntas relacionadas con transporte público, rutas, paradas cercanas y uso de Busveeret, rechazando cualquier solicitud fuera de ese dominio.

#### Scenario: Consulta válida sobre dónde abordar un bus
- **WHEN** el usuario pregunta "Dónde puedo coger el bus para la estación más cercana" enviando su ubicación actual
- **THEN** el asistente consulta los datos de rutas/paradas disponibles y responde con la parada o punto de abordaje recomendado

#### Scenario: Rechazo de consulta ajena al transporte
- **WHEN** el usuario realiza una pregunta ajena al transporte (ej. recetas, programación, política o entretenimiento)
- **THEN** el asistente declina responder y recuerda que solo asiste en temas de transporte

### Requirement: Desacoplamiento de proveedor LLM mediante puerto hexagonal
The system SHALL encapsular el proveedor de IA detrás de un puerto hexagonal para operar inicialmente con el adaptador de Gemini existente y permitir su reemplazo transparente por un modelo Open Source self-hosted sin cambiar la lógica de negocio ni la app Flutter.

#### Scenario: Cambio de adaptador LLM por configuración
- **WHEN** se cambia la configuración del adaptador de `gemini` a `ollama_opensource`
- **THEN** el caso de uso del chat continúa operando con el mismo contrato de entrada/salida y reglas de dominio
