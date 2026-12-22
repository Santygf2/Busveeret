# Tasks: Arquitectura Core, Auth Multi-rol, Empresas (Wompi) y SuperAdmin

## 1. Dominio (Núcleo Hexagonal)
- [x] 1.1 Definir entidades `Usuario`, `Empresa`, `SuscripcionWompi` y `SolicitudAprobacion` en español.
- [x] 1.2 Definir puertos de salida: `PuertoRepositorioUsuarios`, `PuertoRepositorioEmpresas`, `PuertoPasarelaPago`, `PuertoNotificadorOTP` y `PuertoAlmacenamientoArchivos`.

## 2. Aplicación (Casos de Uso)
- [x] 2.1 Implementar casos de uso de registro y login (correo+contraseña, OTP, OAuth) y alternancia de perfil Pasajero <-> Conductor Particular.
- [x] 2.2 Implementar caso de uso de login de Conductor de Bus (cédula + código de empresa).
- [x] 2.3 Implementar registro de empresa con generación de `codigo_empresa` único e inicio de checkout Wompi.
- [x] 2.4 Implementar procesamiento idempotente de webhook Wompi para activación de suscripción.
- [x] 2.5 Implementar casos de uso de SuperAdmin para aprobar/rechazar Conductores Particulares y suspender/reactivar empresas.

## 3. Infraestructura y Adaptadores (FastAPI + PostgreSQL + Redis)
- [x] 3.1 Configurar estructura base de microservicio FastAPI, conexión async a PostgreSQL/Supabase (`asyncpg`) y restricciones únicas (`correo`, `nit`, `codigo_empresa`).
- [x] 3.2 Implementar adaptador de Redis para códigos OTP con TTL y revocación de sesiones.
- [x] 3.3 Implementar adaptador de pasarela Wompi (checkout y validación SHA-256 de webhooks, contraste de la transacción con el API del ambiente y control de referencia, moneda y monto).
- [x] 3.4 Exponer routers REST en español (`/autenticacion`, `/empresas`, `/superadmin`) con middlewares de autorización por rol.

## 4. Flutter UI (Flujos Base)
- [x] 4.1 Revisar `aplicaciones/BusVeeret-iOS` y `aplicaciones/BusVeeret` para extraer flujos y validaciones de login/registro reutilizables.
- [x] 4.2 Construir pantallas de login multi-rol (Pasajero/Particular, Empresa con OTP/OAuth, Conductor de Bus con cédula + código).
- [x] 4.3 Construir selector de cambio de perfil (Pasajero <-> Conductor Particular) y flujo de carga de certificados.
- [x] 4.4 Construir pantalla de pago Wompi para empresas y panel in-app de aprobaciones para SuperAdmin.

## 5. Verificación
- [x] 5.1 Pruebas unitarias de casos de uso (alternancia de rol, validación de código único, webhook Wompi idempotente).
- [x] 5.2 Verificar de forma local el arranque con PostgreSQL y Redis, la entrega OTP con Mailpit y STARTTLS, y el procesamiento simulado de eventos Wompi.
- [x] 5.3 Verificar expiración, consumo único y reintento tras fallo SMTP, y validar los ID tokens de Google con firmas y datos de prueba.
- [ ] 5.4 Confirmar que el proveedor SMTP del piloto entrega el OTP a un buzón autorizado.
- [ ] 5.5 Validar el inicio de sesión Google desde una compilación firmada con la audiencia configurada.
- [ ] 5.6 Completar un checkout Wompi Sandbox con el comercio del piloto y comprobar el webhook público HTTPS y la activación idempotente.

La prueba de Apple con la cuenta y la app firmada depende de que se habilite este proveedor en el piloto.
