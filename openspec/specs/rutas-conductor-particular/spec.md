# rutas-conductor-particular Specification

## Purpose

Permitir a conductores aprobados publicar y operar rutas particulares en curso o programadas con sus condiciones de viaje.

## Requirements

### Requirement: Publicación de ruta en curso o programada
The system SHALL permitir al Conductor Particular aprobado crear rutas indicando origen, destino, trazado, capacidad total de pasajeros, precio individual por persona y modalidad (inicio inmediato o programada con fecha y hora de salida).

#### Scenario: Inicio inmediato de ruta particular
- **WHEN** un conductor particular aprobado configura su ruta, precio por persona, capacidad y presiona iniciar
- **THEN** el sistema publica la ruta en estado `en_curso`, habilita los cupos totales y comienza a transmitir su ubicación en tiempo real

#### Scenario: Programación de ruta particular futura
- **WHEN** un conductor particular aprobado programa una ruta con fecha y hora futura de salida
- **THEN** el sistema publica la ruta en estado `programada` para que pasajeros compatibles puedan verla y solicitar cupos anticipadamente

### Requirement: Política de aceptación de mascotas en el vehículo
The system SHALL permitir al Conductor Particular especificar si acepta mascotas y restringir especies permitidas (ej. solo gatos, solo perros o ambos) y tamaño máximo aceptado.

#### Scenario: Configuración de restricción de mascotas
- **WHEN** el conductor indica que acepta únicamente perros pequeños
- **THEN** el sistema solo muestra su ruta como compatible a pasajeros cuya mascota cumpla esa política
