# reservas-y-cupos-particular Specification

## Purpose

Gestionar solicitudes de reserva y mantener los cupos disponibles correctos al aceptar y cancelar reservas o registrar el descenso.

## Requirements

### Requirement: Búsqueda de vehículos particulares por destino, cupos y mascota
The system SHALL mostrar al pasajero los vehículos particulares en curso o programados que pasan por su destino, tienen cupos disponibles suficientes para la cantidad de personas solicitada y cumplen con la política de mascota (si aplica).

#### Scenario: Visualización de ficha de particular compatible
- **WHEN** el pasajero selecciona uno de los particulares compatibles en el mapa o listado
- **THEN** el sistema muestra placa del vehículo, nombre y foto del conductor, precio individual, cupos disponibles y ETA o hora programada

### Requirement: Solicitud y descuento atómico de cupos al aceptar
The system SHALL permitir al pasajero solicitar N cupos y al conductor aceptar o rechazar la solicitud, descontando los N cupos de forma atómica únicamente cuando el conductor acepta y evitando exceder la capacidad del vehículo.

#### Scenario: Aceptación exitosa de solicitud de cupos
- **WHEN** un vehículo tiene 3 cupos disponibles y el conductor acepta una solicitud de 2 pasajeros
- **THEN** el sistema descuenta atómicamente los cupos dejando 1 disponible y notifica la confirmación al pasajero

#### Scenario: Rechazo por falta de cupos ante concurrencia
- **WHEN** dos pasajeros solicitan los últimos cupos simultáneamente y el conductor intenta aceptar la segunda solicitud después de agotar la capacidad
- **THEN** el sistema rechaza la operación por capacidad insuficiente y mantiene íntegro el cupo en 0

### Requirement: Liberación de cupos por cancelación o descenso
The system SHALL liberar los cupos ocupados cuando el pasajero o el conductor cancelan una reserva confirmada o cuando el conductor marca que el pasajero descendió en su destino.

#### Scenario: Liberación de cupos al descender del vehículo
- **WHEN** el conductor marca al pasajero como `completado/descendido`
- **THEN** el sistema suma nuevamente esos cupos a `cupos_disponibles` de la ruta activa
