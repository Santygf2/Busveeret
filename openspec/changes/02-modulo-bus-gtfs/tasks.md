# Tasks: Módulo Bus (Empresas, Conductores, Pasajeros y GTFS-RT)

## 1. Dominio y Puertos (FastAPI Hexagonal)
- [ ] 1.1 Modelar entidades `ConductorBus`, `RutaBus`, `ParadaBus`, `TurnoHorario` y `ViajeBusActivo` en español.
- [ ] 1.2 Definir puertos `PuertoRepositorioFlota`, `PuertoCalculoETA` (OSRM/Valhalla), `PuertoPublicadorTiempoReal` (Redis) y `PuertoExportadorGTFS`.

## 2. Aplicación (Casos de Uso)
- [ ] 2.1 Implementar CRUD de conductores, turnos, rutas habituales/desvíos y paradas opcionales para empresas.
- [ ] 2.2 Implementar validación de inicio de ruta del conductor (margen de 10 min antes del turno y verificación de que la duración estimada permita finalizar antes del fin de turno).
- [ ] 2.3 Implementar ingesta de telemetría GPS, actualización de `viajes_bus_activos` y publicación GTFS-RT.
- [ ] 2.4 Implementar búsqueda geoespacial (`2dsphere`) de rutas/buses hacia un destino y cálculo de ETA al pasajero.

## 3. Infraestructura y Adaptadores
- [ ] 3.1 Configurar índices `2dsphere` en MongoDB para `rutas_bus` y `viajes_bus_activos`.
- [ ] 3.2 Implementar adaptador OSRM/Valhalla sobre datos OpenStreetMap de Colombia para ETA y trazados.
- [ ] 3.3 Implementar endpoints REST y WebSockets (`/flota/conductores`, `/flota/rutas`, `/conductor-bus/viaje`, `/pasajero/buses/ws`).

## 4. Flutter UI (MapLibre GL + Voz)
- [ ] 4.1 Extraer flujos y componentes reutilizables de `aplicaciones/BusVeeret-iOS` y `aplicaciones/BusVeeret`.
- [ ] 4.2 Integrar MapLibre GL con tiles OpenStreetMap para mapas de empresa y pasajero.
- [ ] 4.3 Construir Dashboard Empresa in-app (CRUD conductores/horarios, rutas/desvíos, paradas opcionales, mapa en vivo activos vs. totales).
- [ ] 4.4 Construir vista Conductor de Bus (selección de ruta, validación visual de turno, transmisión GPS en segundo plano, finalizar ruta).
- [ ] 4.5 Construir vista Pasajero Bus (buscador de destino, buses en vivo, ficha con ruta resaltada/paradas/ETA y motor de alertas de voz pregrabada a 5, 3 y 1 min).

## 5. Verificación
- [ ] 5.1 Pruebas unitarias de regla de horario (margen 10 min y bloqueo por imposibilidad de finalizar).
- [ ] 5.2 Pruebas de integración WebSocket + Redis + MongoDB `2dsphere` simulando múltiples buses y pasajeros.
