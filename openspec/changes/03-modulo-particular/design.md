# Design: Módulo Particular (Viajes en Curso, Programados y Cupos Atómicos)

## Context

El módulo Particular permite a conductores aprobados por SuperAdmin compartir trayectos en carro o buseta propia cobrando una tarifa individual por pasajero (pago en efectivo o acuerdo directo). Soporta viajes en curso en tiempo real y viajes programados a futuro, además de filtrado por mascotas registradas.

## Goals / Non-Goals

**Goals:**
- Garantizar consistencia estricta de `cupos_disponibles` bajo concurrencia mediante operaciones atómicas en MongoDB (`find_one_and_update` con condición `cupos_disponibles >= cantidad_solicitada` o transacciones multi-documento).
- Soportar emparejamiento geoespacial (`2dsphere`) tanto para rutas `en_curso` como `programadas`.

**Non-Goals:**
- Pasarela de pagos in-app para el pasajero.
- Servicio dedicado de transporte de mascotas para escuelas/spas (fase futura).

## Decisions

1. **Control atómico de cupos en MongoDB:**
   - Al aceptar una solicitud, el caso de uso ejecuta una actualización atómica en `rutas_particulares`:
     - Filtro: `{ "_id": ruta_id, "cupos_disponibles": { "$gte": cantidad_pasajeros }, "estado": { "$in": ["en_curso", "programada"] } }`
     - Update: `{ "$inc": { "cupos_disponibles": -cantidad_pasajeros } }`
   - Si no retorna documento modificado, se rechaza la aceptación sin riesgo de overbooking.
   - Al cancelar o marcar descenso, se ejecuta `$inc: { "cupos_disponibles": +cantidad_pasajeros }` con tope `capacidad_total` dentro de transacción junto al cambio de estado de la reserva.
2. **Colecciones MongoDB:**
   - `mascotas`: `_id`, `usuario_id`, `especie`, `raza`, `tamano`, `peso_kg`, `url_carnet_vacunas`.
   - `vehiculos_particulares`: `_id`, `conductor_id`, `placa`, `tipo_vehiculo`, `capacidad_total`, `foto_url`, `estado_aprobacion`.
   - `rutas_particulares`: `_id`, `conductor_id`, `vehiculo_id`, `tipo` (`en_curso` | `programada`), `hora_salida`, `geometria` (`2dsphere`), `ubicacion_actual` (`2dsphere`), `precio_individual_cop`, `capacidad_total`, `cupos_disponibles`, `politica_mascotas`.
   - `reservas_particulares`: `_id`, `ruta_id`, `pasajero_id`, `cantidad_personas`, `lleva_mascota`, `mascota_id`, `estado` (`pendiente` | `aceptada` | `rechazada` | `cancelada` | `completada`).

## Risks / Trade-offs

- **Conductores que olvidan marcar el descenso del pasajero:** *Mitigación:* botón rápido en pantalla activa del conductor y cierre automático de reservas al finalizar la ruta.
