# Proposal: Arquitectura Core, Autenticación Multi-rol, Empresas (Wompi) y SuperAdmin

## Why

Busveeret necesita una base modular de microservicios con Arquitectura Hexagonal en FastAPI, Supabase (PostgreSQL + PostGIS) y Redis que soporte múltiples roles (Pasajero, Conductor Particular, Conductor de Bus, Administrador de Empresa y SuperAdmin) dentro de una única aplicación Flutter, asegurando aislamiento de dominio, monetización B2B con Wompi en Colombia y control de aprobaciones antes de habilitar los módulos operativos de transporte.

## What Changes

- Definir la estructura base de microservicios hexagonales en FastAPI (puertos, adaptadores, entidades en español) conectados a Supabase (PostgreSQL + PostGIS) y Redis Pub/Sub.
- Implementar autenticación multi-rol:
  - Pasajero y Conductor Particular: correo + contraseña, OTP y OAuth (Google/Apple), con alternancia de perfil/dashboard dentro de la misma cuenta.
  - Empresa de Bus: correo corporativo + contraseña, OTP y OAuth, junto con datos empresariales (NIT, razón social, teléfono, dirección, código único de empresa).
  - Conductor de Bus: acceso simplificado únicamente con cédula + código único de empresa.
- Integrar pasarela de pagos **Wompi** (Colombia) para la compra/suscripción de la app por parte de las empresas de bus.
- Crear flujo de **SuperAdmin** dentro de la app para revisar y aprobar/rechazar certificados de Conductores Particulares y gestionar estado de empresas.

### Alcance y Exclusiones
- **En alcance:** Core hexagonal, Auth multi-rol, suscripción Wompi para empresas y panel de aprobaciones SuperAdmin.
- **Fuera de alcance (fases posteriores):** Módulos de Mascotas (escuelas/spa), Paquetes, Red Social (reels + RAG) y Búsqueda/Oferta de Empleo.

## Capabilities

### New Capabilities
- `autenticacion-multirol`: Registro, inicio de sesión por rol, emisión de tokens y alternancia de vista Pasajero/Particular.
- `gestion-empresas-y-wompi`: Registro de empresas de bus, código único corporativo e integración de pagos/suscripción con Wompi.
- `superadmin-aprobaciones`: Revisión y aprobación de documentos de Conductores Particulares y habilitación administrativa por SuperAdmin.

### Modified Capabilities
<!-- Sin capacidades previas -->

## Impact

- Define los contratos base de identidad (`usuario_id`, `empresa_id`, `rol_activo`), middlewares JWT y puertos hexagonales compartidos por los módulos Bus, Particular y Reportes/IA.
- Establece las tablas iniciales en Supabase (PostgreSQL + PostGIS) (`usuarios`, `empresas`, `suscripciones_wompi`, `solicitudes_aprobacion`).
