# Design: Arquitectura Core, Auth Multi-rol, Empresas (Wompi) y SuperAdmin

## Context

Busveeret inicia desde cero en backend y Flutter tomando como referencia funcional los repositorios `aplicaciones/BusVeeret-iOS` y `aplicaciones/BusVeeret`. La app Flutter concentrará las vistas de Pasajero, Conductor Particular, Conductor de Bus, Admin de Empresa y SuperAdmin.

## Goals / Non-Goals

**Goals:**
- Establecer la plantilla estándar de **Arquitectura Hexagonal** para los microservicios FastAPI (`dominio/`, `aplicacion/`, `infraestructura/`).
- Definir el esquema relacional inicial de Supabase (PostgreSQL) y el manejo de sesiones JWT multi-rol con alternancia de perfil.
- Desacoplar Wompi, OTP y OAuth detrás de puertos hexagonales.

**Non-Goals:**
- Implementar la lógica de rutas GTFS, cupos de particulares o chat de IA (cubiertos en los cambios `02`, `03` y `04`).
- Construir un portal web separado en esta fase.

## Decisions

1. **Stack 100% FastAPI (Python async) en lugar de Django + FastAPI:**
   - *Justificación:* Todo el dashboard administrativo vive dentro de Flutter y la persistencia principal es Supabase sobre PostgreSQL. FastAPI async con `asyncpg` y SQL parametrizado mantiene una capa de persistencia asíncrona, unifica contratos Pydantic en español y comparte librerías internas entre microservicios.
2. **Estructura Hexagonal por microservicio:**
   - `dominio/`: entidades, objetos de valor y puertos (`PuertoRepositorioUsuarios`, `PuertoPasarelaPago`, `PuertoNotificadorOTP`).
   - `aplicacion/`: casos de uso (`RegistrarEmpresa`, `AutenticarConductorBus`, `AprobarConductorParticular`).
   - `infraestructura/`: adaptadores FastAPI (routers), PostgreSQL/Supabase (`asyncpg` con SQL parametrizado), Redis (caché OTP y revocación), Wompi HTTP/Webhook, notificador SMTP y validación de ID tokens OAuth. La configuración usa `DATABASE_URL`, TLS para Supabase y `statement_cache_size=0` cuando se conecta mediante Transaction Pooler.
3. **Modelo relacional en Supabase (PostgreSQL):** todas las claves primarias y foráneas usan `UUID`; los adaptadores convierten UUID a `str` al construir entidades y respuestas. Las restricciones únicas preservan las garantías actuales.
   - `usuarios`: `id`, `correo`, `hash_contrasena`, `roles_habilitados`, `rol_activo`, `estado_conductor_particular`, `oauth_proveedores`; `correo` único.
   - `empresas`: `id`, `razon_social`, `nit`, `codigo_empresa`, `correo`, `telefono`, `direccion`, `estado_suscripcion`; `nit` y `codigo_empresa` únicos.
   - `suscripciones_wompi`: `id`, `empresa_id`, `referencia_pago`, `transaccion_wompi_id`, `monto_cop`, `estado`, `vigente_hasta`, `payload_webhook`; referencia de pago única y FK a `empresas`.
   - `solicitudes_aprobacion`: `id`, `usuario_id`, documentos (URLs/hashes), `estado`, `motivo_rechazo`, `revisado_por`, `fecha_revision`; FKs a usuarios y a quien revisa.
   - `conductores_bus`: `id`, `empresa_id`, `cedula`, `nombre`, `horarios_turno`, `activo`; restricción única compuesta `(empresa_id, cedula)`, compartida con el servicio de flota.
4. **Tokens JWT y alternancia de perfil:**
   - El JWT incluye `sub` (`usuario_id`), `roles_habilitados`, `rol_activo` y opcionalmente `empresa_id`. Al alternar entre Pasajero y Conductor Particular, se emite un nuevo par de tokens validando el estado en BD.

5. **Configuración y OTP por entorno:**
   - Los servicios leen `.env` desde `backend/` con Uvicorn o reciben variables de Compose. El arranque comprueba el esquema PostgreSQL y la conexión a Redis. Producción exige persistencia, JWT propio y transporte SMTP con TLS.
   - Redis controla la vigencia, el intervalo de reenvío, los intentos y el consumo único del código. El código nuevo se guarda tras la entrega SMTP. Un fallo libera el bloqueo de envío y permite reintentar.
   - Google y Apple validan la firma con sus llaves públicas y comprueban emisor, audiencia y expiración. La vinculación por correo exige que el proveedor lo haya verificado. Producción rechaza `OAUTH_MODO_PRUEBAS=true`.
6. **Confirmación de pagos Wompi:**
   - El precio y la vigencia se configuran por entorno. La URL de eventos recibe el webhook firmado. La URL de redirección devuelve al usuario a la app.
   - Con Wompi habilitado en producción, tras validar la firma del evento se consulta la transacción contra el API de ese mismo ambiente y se comprueban referencia, moneda y monto. El procesamiento en PostgreSQL es transaccional. Un evento posterior o duplicado no extiende la vigencia de una suscripción ya aprobada.

## Risks / Trade-offs

- **Almacenamiento de certificados de particulares (imágenes/PDF):** Guardar binarios en PostgreSQL degrada rendimiento -> *Mitigación:* Definir un puerto `PuertoAlmacenamientoArchivos` con adaptador local/MinIO S3 self-hosted (Open Source) guardando solo la URL/clave en PostgreSQL.
- **Webhooks duplicados o fuera de orden de Wompi:** *Mitigación:* Idempotencia por `referencia_pago` + verificación obligatoria de firma de eventos Wompi.
