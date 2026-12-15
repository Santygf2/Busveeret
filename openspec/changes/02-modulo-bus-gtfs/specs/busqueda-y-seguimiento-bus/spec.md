# Especificación: Búsqueda y Seguimiento de Bus para Pasajeros

## ADDED Requirements

### Requirement: Mapa general y búsqueda de buses por destino
The system SHALL mostrar al pasajero un mapa OpenStreetMap/MapLibre GL con su ubicación actual y permitir ingresar un destino para listar y ubicar en tiempo real todos los buses cuya ruta pasa por ese destino.

#### Scenario: Búsqueda de buses hacia un destino
- **WHEN** el pasajero ingresa su destino en el módulo Bus
- **THEN** el sistema filtra las rutas activas compatibles y muestra en tiempo real los buses en camino en el mapa

### Requirement: Ficha informativa del bus y ruta resaltada
The system SHALL mostrar al seleccionar un bus en el mapa su precio, nombre de la empresa, trazado completo de la ruta resaltado, paradas autorizadas (si la empresa las configuró) y minutos aproximados de llegada (ETA) al punto del pasajero.

#### Scenario: Selección de bus en el mapa
- **WHEN** el pasajero toca un bus visible en el mapa
- **THEN** el sistema resalta el trazado de su ruta, muestra paradas si aplican y despliega precio, empresa y ETA en minutos

### Requirement: Alertas de voz pregrabada a los 5, 3 y 1 minuto
The system SHALL reproducir alertas de audio pregrabadas cuando un bus seguido o compatible hacia el destino del pasajero alcance un ETA de 5 minutos, 3 minutos y menos de 1 minuto.

#### Scenario: Disparo progresivo de alertas de voz
- **WHEN** el ETA calculado del bus hacia la ubicación del pasajero cruza el umbral de 5, 3 y 1 minuto
- **THEN** la app reproduce el audio correspondiente ("Bus pasa en 5 minutos", "Bus pasa en 3 minutos", "El bus llegará en menos de un minuto") sin repetir el mismo umbral para el mismo bus
