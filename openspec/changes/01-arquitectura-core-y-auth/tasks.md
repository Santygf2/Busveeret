# Tasks: Arquitectura Core, Auth Multi-rol, Empresas (Wompi) y SuperAdmin

## 1. Dominio (Núcleo Hexagonal)
- [ ] 1.1 Definir entidades `Usuario`, `Empresa`, `SuscripcionWompi` y `SolicitudAprobacion` en español.
- [ ] 1.2 Definir puertos de salida: `PuertoRepositorioUsuarios`, `PuertoRepositorioEmpresas`, `PuertoPasarelaPago`, `PuertoNotificadorOTP` y `PuertoAlmacenamientoArchivos`.

## 2. Aplicación (Casos de Uso)
- [ ] 2.1 Implementar casos de uso de registro y login (correo+contraseña, OTP, OAuth) y alternancia de perfil Pasajero <-> Conductor Particular.
- [ ] 2.2 Implementar caso de uso de login de Conductor de Bus (cédula + código de empresa).
- [ ] 2.3 Implementar registro de empresa con generación de `codigo_empresa` único e inicio de checkout Wompi.
- [ ] 2.4 Implementar procesamiento idempotente de webhook Wompi para activación de suscripción.
- [ ] 2.5 Implementar casos de uso de SuperAdmin para aprobar/rechazar Conductores Particulares y suspender/reactivar empresas.

## 3. Infraestructura y Adaptadores (FastAPI + MongoDB + Redis)
- [ ] 3.1 Configurar estructura base de microservicio FastAPI, conexión async a MongoDB (`Motor`) e índices únicos (`correo`, `nit`, `codigo_empresa`).
- [ ] 3.2 Implementar adaptador de Redis para códigos OTP con TTL y revocación de sesiones.
- [ ] 3.3 Implementar adaptador de pasarela Wompi (creación de transacción y validación HMAC de webhooks).
- [ ] 3.4 Exponer routers REST en español (`/autenticacion`, `/empresas`, `/superadmin`) con middlewares de autorización por rol.

## 4. Flutter UI (Flujos Base)
- [x] 4.1 Revisar `aplicaciones/BusVeeret-iOS` y `aplicaciones/BusVeeret` para extraer flujos y validaciones de login/registro reutilizables.
- [ ] 4.2 Construir pantallas de login multi-rol (Pasajero/Particular, Empresa con OTP/OAuth, Conductor de Bus con cédula + código).
- [ ] 4.3 Construir selector de cambio de perfil (Pasajero <-> Conductor Particular) y flujo de carga de certificados.
- [ ] 4.4 Construir pantalla de pago Wompi para empresas y panel in-app de aprobaciones para SuperAdmin.

## 5. Verificación
- [ ] 5.1 Pruebas unitarias de casos de uso (alternancia de rol, validación de código único, webhook Wompi idempotente).
- [ ] 5.2 Pruebas de integración con MongoDB/Redis de endpoints de autenticación y webhooks en sandbox Wompi.
