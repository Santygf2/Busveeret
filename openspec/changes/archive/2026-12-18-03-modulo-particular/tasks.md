# Tasks: Módulo Particular

## 1. Dominio y Puertos (FastAPI Hexagonal)
- [x] 1.1 Definir entidades `Mascota`, `VehiculoParticular`, `RutaParticular`, `PoliticaMascotas` y `ReservaParticular` en español.
- [x] 1.2 Definir puertos `PuertoRepositorioMascotas`, `PuertoRepositorioParticulares` y `PuertoNotificacionesTiempoReal`.

## 2. Aplicación (Casos de Uso)
- [x] 2.1 Implementar registro y consulta de mascotas con validación de foto del carnet de vacunas.
- [x] 2.2 Implementar creación/inicio de rutas en curso y programación de rutas futuras (solo conductores `aprobados`).
- [x] 2.3 Implementar buscador de particulares compatibles (destino geoespacial, `cupos_disponibles >= personas`, política de mascotas).
- [x] 2.4 Implementar solicitud, aceptación con descuento atómico de cupos, rechazo, cancelación y descenso con liberación atómica.

## 3. Infraestructura y Adaptadores
- [x] 3.1 Crear índices GiST de PostGIS en `rutas_particulares.geometria` y `ubicacion_actual`, e índices de consulta en `reservas_particulares`.
- [x] 3.2 Implementar repositorio PostgreSQL con actualizaciones condicionales y transacciones para cupos.
- [x] 3.3 Exponer endpoints REST y WebSocket (`/mascotas`, `/particulares/rutas`, `/particulares/reservas`).

## 4. Flutter UI
- [x] 4.1 Construir formulario de registro de mascota (especie, raza, tamaño, peso, foto carnet de vacunas) reutilizable desde perfil y flujo Particular.
- [x] 4.2 Construir dashboard de Conductor Particular (crear ruta en curso o programada, política de mascotas, precio, gestión de solicitudes entrantes y descenso).
- [x] 4.3 Construir vista Pasajero Particular (selector de personas/mascota/destino, mapa + lista de programados, ficha con placa/foto/precio/ETA y seguimiento de solicitud).

## 5. Verificación
- [x] 5.1 Pruebas de concurrencia simulando solicitudes simultáneas sobre el último cupo disponible para garantizar cero overbooking.
- [x] 5.2 Pruebas de filtrado por política de mascotas y flujo completo en curso y programado.
- [x] 5.3 Verificar en Supabase que solo se acepta una de dos reservas por el último cupo y que se restituye al cancelar. Probar la búsqueda HTTP de Flutter y la compatibilidad con los parámetros originales.
