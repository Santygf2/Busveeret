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
   - `infraestructura/`: adaptadores FastAPI (routers), PostgreSQL/Supabase (`asyncpg` con SQL parametrizado), Redis (caché OTP y revocación), Wompi HTTP/Webhook y cliente OAuth. La configuración usa `DATABASE_URL`, TLS para Supabase y `statement_cache_size=0` cuando se conecta mediante Transaction Pooler.
3. **Modelo relacional en Supabase (PostgreSQL):** todas las claves primarias y foráneas usan `UUID`; los adaptadores convierten UUID a `str` al construir entidades y respuestas. Las restricciones únicas preservan las garantías actuales.
   - `usuarios`: `id`, `correo`, `hash_contrasena`, `roles_habilitados`, `rol_activo`, `estado_conductor_particular`, `oauth_proveedores`; `correo` único.
   - `empresas`: `id`, `razon_social`, `nit`, `codigo_empresa`, `correo`, `telefono`, `direccion`, `estado_suscripcion`; `nit` y `codigo_empresa` únicos.
   - `suscripciones_wompi`: `id`, `empresa_id`, `referencia_pago`, `transaccion_wompi_id`, `monto_cop`, `estado`, `vigente_hasta`, `payload_webhook`; referencia de pago única y FK a `empresas`.
   - `solicitudes_aprobacion`: `id`, `usuario_id`, documentos (URLs/hashes), `estado`, `motivo_rechazo`, `revisado_por`, `fecha_revision`; FKs a usuarios y a quien revisa.
   - `conductores_bus`: `id`, `empresa_id`, `cedula`, `nombre`, `horarios_turno`, `activo`; restricción única compuesta `(empresa_id, cedula)`, compartida con el servicio de flota.
4. **Tokens JWT y alternancia de perfil:**
   - El JWT incluye `sub` (`usuario_id`), `roles_habilitados`, `rol_activo` y opcionalmente `empresa_id`. Al alternar entre Pasajero y Conductor Particular, se emite un nuevo par de tokens validando el estado en BD.

## Risks / Trade-offs

- **Almacenamiento de certificados de particulares (imágenes/PDF):** Guardar binarios en PostgreSQL degrada rendimiento -> *Mitigación:* Definir un puerto `PuertoAlmacenamientoArchivos` con adaptador local/MinIO S3 self-hosted (Open Source) guardando solo la URL/clave en PostgreSQL.
- **Webhooks duplicados o fuera de orden de Wompi:** *Mitigación:* Idempotencia por `referencia_pago` + verificación obligatoria de firma de eventos Wompi.
