# Proposal: Módulo Particular (Viajes Compartidos, Mascotas y Control Atómico de Cupos)

## Why

Personas con vehículo propio (carro o buseta particular) realizan trayectos diarios con cupos disponibles que pueden monetizarse cobrando por pasajero, mientras los usuarios necesitan una alternativa en tiempo real o programada que además permita viajar con mascotas registradas de forma segura y controlada.

## What Changes

- Implementar el **Registro de Mascota** del pasajero (especie, raza, tamaño, peso y foto del carnet de vacunas), obligatorio para solicitar viajes particulares con mascota.
- Implementar la vista de **Conductor Particular** (habilitada tras aprobación de certificados por SuperAdmin): creación e inicio de rutas **en curso** o **programadas** con hora de salida, origen/destino, precio individual por pasajero, capacidad máxima y reglas de admisión de mascotas (sí/no, especie, tamaño máximo).
- Implementar la vista de **Pasajero (Particular)**: búsqueda por destino, cantidad de personas y si lleva mascota; visualización en tiempo real de particulares en ruta o programados que cubren el destino; ficha del vehículo (placa, nombre y foto del conductor, precio, ETA) y solicitud de cupos.
- Implementar aceptación/rechazo de solicitudes por el conductor con **descuento y liberación atómica de cupos** en Supabase (PostgreSQL + PostGIS) sin exceder la capacidad del vehículo.

### Alcance y Exclusiones
- **En alcance:** Viajes particulares en curso e inmediatos, rutas programadas futuras, registro de mascotas del pasajero y gestión atómica de cupos. Pago acordado/en efectivo directo con el conductor.
- **Fuera de alcance:** Pasarela de pagos para viajes particulares, módulo de transporte exclusivo de Mascotas (escuelas/spa), Paquetes, Red Social y Empleo.

## Capabilities

### New Capabilities
- `perfil-y-registro-mascota`: Gestión del perfil de mascota con foto de carnet de vacunas como prerrequisito para viajes pet-friendly.
- `rutas-conductor-particular`: Publicación de rutas en curso o programadas, configuración de tarifa individual, capacidad y política de mascotas.
- `reservas-y-cupos-particular`: Búsqueda por destino/cupos/mascota, solicitud de abordaje y descuento/liberación atómica de asientos al aceptar/cancelar.

### Modified Capabilities
<!-- Sin capacidades previas -->

## Impact

- Añade microservicio de viajes particulares en FastAPI con transacciones atómicas en Supabase (PostgreSQL + PostGIS) para evitar sobreventa de cupos (`cupos_disponibles`).
- Conecta con `autenticacion-multirol` (alternancia de perfil Pasajero <-> Conductor Particular) y `superadmin-aprobaciones` (estado `aprobado` requerido para conducir).
