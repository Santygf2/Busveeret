# Especificación: Aprobaciones de SuperAdmin

## ADDED Requirements

### Requirement: Revisión y aprobación de Conductores Particulares
The system SHALL proporcionar un panel in-app exclusivo para el rol `superadmin` donde se listen solicitudes de Conductores Particulares con sus certificados (licencia, SOAT, tarjeta de propiedad, antecedentes y foto) para aprobarlas o rechazarlas.

#### Scenario: Aprobación de conductor particular
- **WHEN** el SuperAdmin revisa los certificados de un aspirante y selecciona `aprobar`
- **THEN** el sistema cambia el estado del conductor a `aprobado`, registra fecha/auditoría y le habilita la publicación de rutas

#### Scenario: Rechazo con motivo obligatorio
- **WHEN** el SuperAdmin selecciona `rechazar` indicando el motivo (ej. SOAT vencido o foto ilegible)
- **THEN** el sistema marca la solicitud como `rechazada` y notifica el motivo al usuario para reenvío

### Requirement: Auditoría de empresas por SuperAdmin
The system SHALL permitir al SuperAdmin visualizar el listado de empresas registradas, su estado de suscripción Wompi y suspender o reactivar una empresa ante incumplimientos.

#### Scenario: Suspensión manual de empresa
- **WHEN** el SuperAdmin suspende una empresa activa indicando justificación
- **THEN** el sistema bloquea el acceso de su dashboard y de sus conductores hasta su reactivación
