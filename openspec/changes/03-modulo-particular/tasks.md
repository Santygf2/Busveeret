# Tasks: Módulo Particular

## 1. Dominio y Puertos (FastAPI Hexagonal)
- [ ] 1.1 Definir entidades `Mascota`, `VehiculoParticular`, `RutaParticular`, `PoliticaMascotas` y `ReservaParticular` en español.
- [ ] 1.2 Definir puertos `PuertoRepositorioMascotas`, `PuertoRepositorioParticulares` y `PuertoNotificacionesTiempoReal`.

## 2. Aplicación (Casos de Uso)
- [ ] 2.1 Implementar registro y consulta de mascotas con validación de foto del carnet de vacunas.
- [ ] 2.2 Implementar creación/inicio de rutas en curso y programación de rutas futuras (solo conductores `aprobados`).
- [ ] 2.3 Implementar buscador de particulares compatibles (destino geoespacial, `cupos_disponibles >= personas`, política de mascotas).
- [ ] 2.4 Implementar solicitud, aceptación con descuento atómico de cupos, rechazo, cancelación y descenso con liberación atómica.

## 3. Infraestructura y Adaptadores
- [ ] 3.1 Crear índices MongoDB (`2dsphere` en `rutas_particulares.geometria` y `ubicacion_actual`, índices en `reservas_particulares`).
- [ ] 3.2 Implementar repositorio MongoDB con transacciones/operaciones atómicas (`find_one_and_update`) para cupos.
- [ ] 3.3 Exponer endpoints REST y WebSocket (`/mascotas`, `/particulares/rutas`, `/particulares/reservas`).

## 4. Flutter UI
- [ ] 4.1 Construir formulario de registro de mascota (especie, raza, tamaño, peso, foto carnet de vacunas) reutilizable desde perfil y flujo Particular.
- [ ] 4.2 Construir dashboard de Conductor Particular (crear ruta en curso o programada, política de mascotas, precio, gestión de solicitudes entrantes y descenso).
- [ ] 4.3 Construir vista Pasajero Particular (selector de personas/mascota/destino, mapa + lista de programados, ficha con placa/foto/precio/ETA y seguimiento de solicitud).

## 5. Verificación
- [ ] 5.1 Pruebas de concurrencia simulando solicitudes simultáneas sobre el último cupo disponible para garantizar cero overbooking.
- [ ] 5.2 Pruebas de filtrado por política de mascotas y flujo completo en curso y programado.
