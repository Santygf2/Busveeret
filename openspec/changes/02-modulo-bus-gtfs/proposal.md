# Proposal: Módulo Bus (Empresas, Conductores, Pasajeros y GTFS en Tiempo Real)

## Why

Los pasajeros pierden el bus o esperan 20+ minutos en la calle por falta de visibilidad en tiempo real sobre dónde viene el vehículo y cuánto tarda en llegar. Las empresas de transporte tampoco cuentan con un tablero unificado económico (Open Source) para gestionar horarios, rutas, paradas opcionales y ubicación en vivo de su flota.

## What Changes

- Implementar el **Dashboard de Empresa de Bus** dentro de la app Flutter: CRUD de conductores, control de horarios, vista de conductores activos vs. totales, mapa en tiempo real de la flota, asignación de rutas habituales (y alternas por eventos/cierres) y configuración opcional de paradas.
- Implementar la vista de **Conductor de Bus**: login con cédula + código de empresa, selección e inicio de ruta con validación estricta de turno (margen de 10 minutos antes del inicio; bloqueo si el tiempo estimado de ruta impide finalizar dentro del turno), emisión GPS en tiempo real (GTFS-RT), reporte de anomalías y cierre de ruta.
- Implementar la vista de **Pasajero (Bus)**: mapa con OpenStreetMap + MapLibre GL, búsqueda por destino, visualización en vivo de buses que pasan por el destino, ficha informativa (precio, empresa, ruta resaltada, ETA en minutos), visualización de paradas (cuando la empresa las habilite) y alertas de voz pregrabada a los **5, 3 y 1 minuto**.

### Alcance y Exclusiones
- **En alcance:** Operación completa de buses urbanos/intermunicipales sobre GTFS estático + GTFS-RT y ruteo Open Source (OSRM/Valhalla). El pasajero paga en efectivo o directo al conductor.
- **Fuera de alcance:** Pago digital del pasaje de bus dentro de la app, dashboard web independiente (se evaluará en fase posterior), Mascotas, Paquetes, Red Social y Empleo.

## Capabilities

### New Capabilities
- `administracion-flota-bus`: CRUD de conductores, turnos, rutas (habituales/alternas), paradas opcionales y monitoreo en vivo para empresas de bus.
- `operacion-conductor-bus`: Validación de horario (margen 10 min y regla de finalización en turno), transmisión GPS GTFS-RT y cierre de recorrido.
- `busqueda-y-seguimiento-bus`: Mapa MapLibre GL/OSM, filtrado de buses por destino, cálculo de ETA y alertas de voz pregrabadas (5, 3 y 1 min).

### Modified Capabilities
<!-- Sin capacidades previas -->

## Impact

- Introduce el microservicio de flota y telemetría en FastAPI con Redis Pub/Sub y WebSockets.
- Incorpora motor de ruteo Open Source (OSRM/Valhalla) sobre OpenStreetMap y soporte de feeds GTFS estático y GTFS-Realtime.
- Se nutre de la ingeniería inversa de `aplicaciones/BusVeeret-iOS` y `aplicaciones/BusVeeret` para mantener paridad de flujos clave.
