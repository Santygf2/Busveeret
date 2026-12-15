# Especificación: Gestión de Empresas y Suscripción Wompi

## ADDED Requirements

### Requirement: Registro de empresa de transporte y código único
The system SHALL registrar empresas de bus con razón social, NIT, correo corporativo, teléfono, dirección y generar un código único irrepetible para vincular a sus conductores.

#### Scenario: Creación exitosa de empresa
- **WHEN** una empresa completa el formulario de registro con un NIT y correo corporativo únicos
- **THEN** el sistema crea la empresa en estado `pendiente_pago` y genera un `codigo_empresa` único

#### Scenario: NIT duplicado
- **WHEN** se intenta registrar una empresa con un NIT ya existente
- **THEN** el sistema rechaza el registro con un conflicto de unicidad

### Requirement: Compra y suscripción mediante pasarela Wompi
The system SHALL integrar la pasarela Wompi (Colombia, COP) para que las empresas paguen la suscripción de uso de la plataforma y reciban confirmación vía webhook firmado.

#### Scenario: Activación automática tras pago aprobado en Wompi
- **WHEN** Wompi envía un webhook de transacción `APPROVED` con firma HMAC válida asociado a una referencia de suscripción
- **THEN** el sistema actualiza la suscripción a `activa`, registra la fecha de vigencia y habilita el dashboard de la empresa

#### Scenario: Pago rechazado o firma inválida
- **WHEN** el webhook reporta estado `DECLINED` o la firma criptográfica no coincide
- **THEN** el sistema mantiene la empresa en `pendiente_pago` y registra el intento en auditoría
