# Especificación: Autenticación Multi-rol

## ADDED Requirements

### Requirement: Registro y acceso de pasajero y conductor particular
The system SHALL permitir el registro e inicio de sesión de cuentas de usuario general (Pasajero y Conductor Particular) mediante correo con contraseña, verificación OTP y proveedores OAuth (Google/Apple).

#### Scenario: Registro exitoso con correo y OTP
- **WHEN** un usuario envía un correo no registrado, contraseña segura y código OTP válido
- **THEN** el sistema crea el usuario con perfil base `pasajero` y retorna tokens JWT de acceso y refresco

#### Scenario: Inicio de sesión con OAuth
- **WHEN** un usuario se autentica con un ID token de Google o Apple cuya firma, emisor, audiencia y expiración son válidos y cuyo correo fue verificado por el proveedor
- **THEN** el sistema crea o vincula la cuenta y retorna la sesión activa

#### Scenario: Fallo de entrega del código OTP
- **WHEN** el transporte SMTP configurado falla al enviar un código
- **THEN** el sistema informa el fallo, no habilita el código nuevo y permite reintentar

#### Scenario: Protección del código OTP
- **WHEN** se solicita o verifica un código OTP
- **THEN** el sistema aplica el intervalo de reenvío, los intentos máximos y la vigencia configurados, y un código válido se puede consumir una sola vez

### Requirement: Alternancia entre perfil Pasajero y Conductor Particular
The system SHALL permitir que una misma cuenta alterne entre el dashboard de Pasajero y el de Conductor Particular sin cerrar sesión, validando la aprobación para operar como conductor.

#### Scenario: Cambio a perfil Conductor Particular aprobado
- **WHEN** un usuario autenticado con estado de conductor `aprobado` solicita cambiar su rol activo a `conductor_particular`
- **THEN** el sistema actualiza el contexto de sesión y habilita el dashboard de Conductor Particular

#### Scenario: Cambio rechazado por falta de aprobación
- **WHEN** un usuario sin aprobación de SuperAdmin intenta activar el dashboard de `conductor_particular`
- **THEN** el sistema bloquea la operación de rutas y muestra el flujo de carga de certificados o estado pendiente

### Requirement: Acceso de Conductor de Bus con cédula y código de empresa
The system SHALL autenticar al Conductor de Bus únicamente mediante su número de cédula y el código único de su empresa, sin requerir correo ni contraseña adicional.

#### Scenario: Inicio de sesión válido de conductor de bus
- **WHEN** un conductor envía una cédula activa asociada a una empresa con suscripción vigente y código único coincidente
- **THEN** el sistema emite un token JWT con rol `conductor_bus` y su `empresa_id`

#### Scenario: Empresa con suscripción inactiva o código inválido
- **WHEN** el código de empresa no existe o la empresa no tiene suscripción activa en Wompi
- **THEN** el sistema rechaza el acceso con error de autorización

### Requirement: Acceso de Empresa de Bus
The system SHALL autenticar cuentas administrativas de Empresa de Bus mediante correo corporativo, contraseña, OTP y OAuth.

#### Scenario: Inicio de sesión corporativo válido
- **WHEN** una empresa registrada ingresa correo corporativo, contraseña y OTP válidos (o OAuth autorizado)
- **THEN** el sistema emite un token JWT con rol `admin_empresa` vinculado a su `empresa_id`
