# reportes-incidentes-waze Specification

## Purpose

Notificar incidentes en rutas de bus y validar los avisos de pasajeros con la telemetría disponible antes de publicarlos.

## Requirements

### Requirement: Reporte de anomalías por Conductor de Bus
The system SHALL permitir al Conductor de Bus con ruta activa reportar anomalías operativas (`trancon_fuerte`, `accidente`, `falla_vehiculo`) y difundirlas inmediatamente a su empresa y a los pasajeros de esa ruta.

#### Scenario: Publicación inmediata de anomalía del conductor
- **WHEN** el conductor envía un reporte de `trancon_fuerte` o `falla_vehiculo` durante un viaje activo
- **THEN** el sistema publica el incidente como `activo` en tiempo real para la empresa y los pasajeros que consulten esa ruta

### Requirement: Reportes de pasajeros con validación anti-falsos (5 minutos / 30 metros)
The system SHALL recibir reportes de pasajeros sobre un bus (`choque`, `falla_bus`, `bus_parado`) en estado `pendiente_validacion` y activarlos públicamente solo cuando la telemetría del bus confirme permanencia mínima de 5 minutos dentro de un radio máximo de 30 metros.

#### Scenario: Activación de reporte tras 5 minutos detenido en radio de 30 m
- **WHEN** un pasajero reporta `bus_parado` o `falla_bus` y el historial GPS del vehículo muestra que lleva al menos 5 minutos dentro de un radio de 30 metros (o alcanza los 5 minutos tras el reporte)
- **THEN** el sistema cambia el reporte a `activo` y lo hace visible a todos los usuarios que consulten esa ruta

#### Scenario: Descarte de reporte falso cuando el bus sigue en movimiento
- **WHEN** un pasajero reporta `choque` o `bus_parado` pero el bus recorre más de 30 metros antes de cumplir 5 minutos detenido
- **THEN** el sistema descarta el reporte sin mostrarlo a los demás usuarios
