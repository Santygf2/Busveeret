# Design: Módulo Particular (Viajes en Curso, Programados y Cupos Atómicos)

## Context

El módulo Particular permite a conductores aprobados por SuperAdmin compartir trayectos en carro o buseta propia cobrando una tarifa individual por pasajero (pago en efectivo o acuerdo directo). Soporta viajes en curso en tiempo real y viajes programados a futuro, además de filtrado por mascotas registradas.

## Goals / Non-Goals

**Goals:**
- Garantizar consistencia estricta de `cupos_disponibles` bajo concurrencia mediante actualizaciones SQL atómicas condicionadas y transacciones PostgreSQL.
- Soportar emparejamiento geoespacial con PostGIS tanto para rutas `en_curso` como `programadas`.

**Non-Goals:**
- Pasarela de pagos in-app para el pasajero.
- Servicio dedicado de transporte de mascotas para escuelas/spas (fase futura).

## Decisions

1. **Control atómico de cupos en PostgreSQL:**
   - Al aceptar una solicitud, una sentencia parametrizada decrementa cupos solo si `id = ruta_id`, `cupos_disponibles >= cantidad_solicitada` y el estado permite reservas; devuelve la fila actualizada con `RETURNING`.
   - Si no devuelve fila, se rechaza la aceptación sin riesgo de overbooking. La actualización de la reserva y el descuento se confirman en una transacción.
   - Al cancelar o marcar descenso, una actualización transaccional incrementa cupos solo cuando el resultado no supera `capacidad_total`, junto con el cambio de estado de la reserva.
2. **Modelo relacional en Supabase (PostgreSQL + PostGIS):** claves primarias/foráneas `UUID`, serializadas como `str` por los adaptadores.
   - `mascotas`: `id`, `usuario_id`, `especie`, `raza`, `tamano`, `peso_kg`, `url_carnet_vacunas`; FK a `usuarios`.
   - `vehiculos_particulares`: `id`, `conductor_id`, `placa`, `tipo_vehiculo`, `capacidad_total`, `foto_url`, `estado_aprobacion`; FK al usuario conductor e índice único de placa.
   - `rutas_particulares`: `id`, `conductor_id`, `vehiculo_id`, `tipo` (`en_curso` | `programada`), `hora_salida`, `geometria geography(LineString, 4326)`, `ubicacion_actual geography(Point, 4326)`, `precio_individual_cop`, `capacidad_total`, `cupos_disponibles`, `politica_mascotas`; FKs y GIST para geometría y ubicación.
   - `reservas_particulares`: `id`, `ruta_id`, `pasajero_id`, `cantidad_personas`, `lleva_mascota`, `mascota_id`, `estado`; FKs e índices por ruta, pasajero y estado.
   - La búsqueda de proximidad usa `ST_DWithin`. Los adaptadores de `infraestructura/` convierten geometrías con `ST_GeomFromGeoJSON`/`ST_AsGeoJSON`, SRID 4326 y coordenadas `[longitud, latitud]`, preservando los contratos HTTP y WebSocket existentes. La búsqueda conserva `destino_lat` y `destino_lon` en OpenAPI y acepta además `lat_destino` y `lon_destino` para Flutter. Si llegan ambos formatos, prevalecen los nombres originales.

## Risks / Trade-offs

- **Conductores que olvidan marcar el descenso del pasajero:** *Mitigación:* botón rápido en pantalla activa del conductor y cierre automático de reservas al finalizar la ruta.
