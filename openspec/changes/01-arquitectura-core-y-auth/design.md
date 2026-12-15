# Design: Arquitectura Core, Auth Multi-rol, Empresas (Wompi) y SuperAdmin

## Context

Busveeret inicia desde cero en backend y Flutter tomando como referencia funcional los repositorios `aplicaciones/BusVeeret-iOS` y `aplicaciones/BusVeeret`. La app Flutter concentrará las vistas de Pasajero, Conductor Particular, Conductor de Bus, Admin de Empresa y SuperAdmin.

## Goals / Non-Goals

**Goals:**
- Establecer la plantilla estándar de **Arquitectura Hexagonal** para los microservicios FastAPI (`dominio/`, `aplicacion/`, `infraestructura/`).
- Definir el esquema inicial de MongoDB y el manejo de sesiones JWT multi-rol con alternancia de perfil.
- Desacoplar Wompi, OTP y OAuth detrás de puertos hexagonales.

**Non-Goals:**
- Implementar la lógica de rutas GTFS, cupos de particulares o chat de IA (cubiertos en los cambios `02`, `03` y `04`).
- Construir un portal web separado en esta fase.

## Decisions

1. **Stack 100% FastAPI (Python async) en lugar de Django + FastAPI:**
   - *Justificación:* Todo el dashboard administrativo vive dentro de Flutter y la persistencia principal es MongoDB. Usar FastAPI con `Motor` (driver async de MongoDB) evita mantener dos frameworks, unifica contratos Pydantic en español y comparte librerías internas entre microservicios.
2. **Estructura Hexagonal por microservicio:**
   - `dominio/`: entidades, objetos de valor y puertos (`PuertoRepositorioUsuarios`, `PuertoPasarelaPago`, `PuertoNotificadorOTP`).
   - `aplicacion/`: casos de uso (`RegistrarEmpresa`, `AutenticarConductorBus`, `AprobarConductorParticular`).
   - `infraestructura/`: adaptadores FastAPI (routers), MongoDB (`Motor`), Redis (caché OTP y revocación), Wompi HTTP/Webhook y cliente OAuth.
3. **Modelo de colecciones MongoDB:**
   - `usuarios`: `_id`, `correo`, `hash_contrasena`, `roles_habilitados` (`["pasajero", "conductor_particular"]`, `["admin_empresa"]`, `["superadmin"]`), `rol_activo`, `estado_conductor_particular`, `oauth_proveedores`.
   - `empresas`: `_id`, `razon_social`, `nit` (índice único), `codigo_empresa` (índice único), `correo`, `telefono`, `direccion`, `estado_suscripcion`.
   - `suscripciones_wompi`: `_id`, `empresa_id`, `referencia_pago`, `transaccion_wompi_id`, `monto_cop`, `estado`, `vigente_hasta`, `payload_webhook`.
   - `solicitudes_aprobacion`: `_id`, `usuario_id`, `documentos` (URLs/hashes de licencia, SOAT, tarjeta propiedad, antecedentes), `estado`, `motivo_rechazo`, `revisado_por`, `fecha_revision`.
4. **Tokens JWT y alternancia de perfil:**
   - El JWT incluye `sub` (`usuario_id`), `roles_habilitados`, `rol_activo` y opcionalmente `empresa_id`. Al alternar entre Pasajero y Conductor Particular, se emite un nuevo par de tokens validando el estado en BD.

## Risks / Trade-offs

- **Almacenamiento de certificados de particulares (imágenes/PDF):** Guardar binarios en MongoDB degrada rendimiento -> *Mitigación:* Definir un puerto `PuertoAlmacenamientoArchivos` con adaptador local/MinIO S3 self-hosted (Open Source) guardando solo la URL/clave en MongoDB.
- **Webhooks duplicados o fuera de orden de Wompi:** *Mitigación:* Idempotencia por `referencia_pago` + verificación obligatoria de firma de eventos Wompi.
