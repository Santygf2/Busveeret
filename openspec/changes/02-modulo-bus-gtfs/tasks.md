# Tasks: Módulo Bus (Empresas, Conductores, Pasajeros y GTFS-RT)

## 1. Dominio y Puertos (FastAPI Hexagonal)
- [x] 1.1 Modelar entidades `ConductorBus`, `RutaBus`, `ParadaBus`, `TurnoHorario` y `ViajeBusActivo` en español.
- [x] 1.2 Definir puertos `PuertoRepositorioFlota`, `PuertoCalculoETA` (OSRM/Valhalla), `PuertoPublicadorTiempoReal` (Redis) y `PuertoExportadorGTFS`.

## 2. Aplicación (Casos de Uso)
- [x] 2.1 Implementar CRUD de conductores, turnos, rutas habituales/desvíos y paradas opcionales para empresas.
- [x] 2.2 Implementar validación de inicio de ruta del conductor (margen de 10 min antes del turno y verificación de que la duración estimada permita finalizar antes del fin de turno).
- [x] 2.3 Implementar ingesta de telemetría GPS, actualización de `viajes_bus_activos` y publicación GTFS-RT.
- [x] 2.4 Implementar búsqueda geoespacial con PostGIS de rutas/buses hacia un destino y cálculo de ETA al pasajero.

## 3. Infraestructura y Adaptadores
- [x] 3.1 Configurar índices GiST en PostGIS para trazados, desvíos, paradas y ubicaciones de viajes activos.
- [x] 3.2 Implementar adaptador OSRM/Valhalla sobre datos OpenStreetMap de Colombia para ETA y trazados.
- [x] 3.3 Implementar endpoints REST y WebSockets (`/flota/conductores`, `/flota/rutas`, `/conductor-bus/viaje`, `/pasajero/buses/ws`).

## 4. Flutter UI (MapLibre GL + Voz)
- [x] 4.1 Extraer flujos y componentes reutilizables de `aplicaciones/BusVeeret-iOS` y `aplicaciones/BusVeeret`.
- [x] 4.2 Integrar MapLibre GL con tiles OpenStreetMap para mapas de empresa y pasajero.
- [x] 4.3 Construir Dashboard Empresa in-app (CRUD conductores/horarios, rutas/desvíos, paradas opcionales, mapa en vivo activos vs. totales).
- [x] 4.4 Construir vista Conductor de Bus (selección de ruta, validación visual de turno, transmisión GPS en segundo plano, finalizar ruta).
- [x] 4.5 Construir vista Pasajero Bus (buscador de destino, buses en vivo, ficha con ruta resaltada/paradas/ETA y motor de alertas de voz pregrabada a 5, 3 y 1 min).

## 5. Verificación
- [x] 5.1 Pruebas unitarias de regla de horario (margen 10 min y bloqueo por imposibilidad de finalizar).
- [x] 5.2 Verificar flujos de flota y búsqueda con Supabase y la entrega de eventos a WebSocket vía Redis.
- [x] 5.3 Probar el cálculo ETA con OSRM local en una zona de Cali y el cálculo de respaldo fuera del extracto.
- [ ] 5.4 Validar el grafo OSRM del entorno del piloto con rutas representativas de su zona de operación.
