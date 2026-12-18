# perfil-y-registro-mascota Specification

## Purpose

Permitir que el pasajero registre sus mascotas y presente el carnet de vacunas para solicitar viajes particulares.

## Requirements

### Requirement: Registro de mascota del pasajero
The system SHALL permitir al pasajero registrar una o más mascotas con especie, raza, tamaño, peso y fotografía obligatoria del carnet de vacunas, tanto en el registro inicial como posteriormente desde su perfil.

#### Scenario: Registro completo de mascota
- **WHEN** el pasajero envía especie, raza, tamaño, peso y la foto del carnet de vacunas
- **THEN** el sistema almacena la mascota asociada a su perfil y la habilita para solicitar viajes particulares con mascota

#### Scenario: Solicitud de viaje con mascota sin registro previo
- **WHEN** un pasajero marca la opción de viajar con mascota en el módulo Particular sin tener una mascota registrada
- **THEN** el sistema bloquea la solicitud y redirige al formulario de registro de mascota
