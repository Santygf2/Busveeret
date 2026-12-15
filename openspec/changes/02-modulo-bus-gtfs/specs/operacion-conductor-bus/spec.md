# Especificación: Operación de Conductor de Bus

## ADDED Requirements

### Requirement: Inicio de ruta sujeto a horario y margen de 10 minutos
The system SHALL permitir al conductor de bus iniciar una ruta asignada únicamente desde 10 minutos antes del inicio de su turno y si el tiempo estimado de recorrido permite finalizarla antes del fin del turno.

#### Scenario: Inicio permitido dentro del margen de 10 minutos
- **WHEN** un conductor con turno 06:00–14:00 intenta iniciar a las 05:52 una ruta cuya duración estimada es de 60 minutos
- **THEN** el sistema valida el horario, inicia el viaje activo y comienza a recibir su telemetría GPS

#### Scenario: Inicio bloqueado por turno insuficiente para finalizar
- **WHEN** un conductor con turno hasta las 14:00 intenta iniciar a las 13:30 una ruta cuya duración estimada es de 50 minutos
- **THEN** el sistema impide iniciar la ruta e informa que no alcanzará a finalizarla dentro de su horario

### Requirement: Transmisión de telemetría GPS en tiempo real (GTFS-RT)
The system SHALL recibir y publicar las coordenadas GPS, velocidad y rumbo del bus activo en intervalos continuos mientras la ruta esté en curso.

#### Scenario: Actualización de posición del bus
- **WHEN** la app del conductor envía un punto GPS válido de su ruta activa
- **THEN** el sistema actualiza la posición en caché, publica el evento en tiempo real y actualiza el feed GTFS-Realtime

### Requirement: Finalización de ruta por el conductor
The system SHALL permitir al conductor finalizar su ruta activa al completar el recorrido, deteniendo la difusión pública de ubicación del vehículo.

#### Scenario: Cierre exitoso de recorrido
- **WHEN** el conductor presiona finalizar ruta
- **THEN** el sistema marca el viaje como `finalizado`, cierra el stream de posición y actualiza el contador de conductores activos
