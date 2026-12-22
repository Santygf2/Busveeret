# Tasks: Reportes Colaborativos y Chat IA de Transporte

## 1. Dominio y Puertos (FastAPI Hexagonal)
- [x] 1.1 Definir entidades `ReporteIncidente` y `ConsultaTransporte` en español.
- [x] 1.2 Definir puertos `PuertoRepositorioReportes`, `PuertoEvaluadorPermanenciaGPS` y `PuertoAsistenteIA`.

## 2. Aplicación (Casos de Uso)
- [x] 2.1 Implementar publicación inmediata de anomalías reportadas por Conductor de Bus.
- [x] 2.2 Implementar lógica de validación espacio-temporal (5 minutos en radio <= 30 metros) para reportes de pasajeros.
- [x] 2.3 Implementar caso de uso de Chat IA que inyecta paradas/rutas cercanas desde PostgreSQL/PostGIS y GTFS y rechaza temas fuera de transporte.

## 3. Infraestructura y Adaptadores
- [x] 3.1 Implementar caché de ventana deslizante de posiciones GPS en Redis y cálculo Haversine.
- [x] 3.2 Implementar los adaptadores Gemini y Ollama tras `PuertoAsistenteIA`, con rate limiting en Redis.
- [x] 3.3 Exponer endpoints REST y WebSocket (`/reportes/conductor`, `/reportes/pasajero`, `/asistente-ia/consultar`).

## 4. Flutter UI
- [x] 4.1 Añadir botón de reporte de anomalías en la vista activa del Conductor de Bus.
- [x] 4.2 Añadir reporte estilo Waze en la vista del Pasajero (con indicador de validación / alertas visibles en ruta).
- [x] 4.3 Construir pantalla de Chat IA de transporte en Flutter.

## 5. Verificación
- [x] 5.1 Pruebas unitarias de la regla 5 min / 30 m (caso positivo detenido, caso negativo por movimiento > 30 m y deriva GPS < 30 m).
- [x] 5.2 Pruebas de contrato del `PuertoAsistenteIA` verificando rechazo de temas fuera de transporte y respuestas basadas en paradas reales.

La consulta real a Gemini queda por verificar con la clave del entorno si se habilita ese proveedor. Las pruebas del filtro temático y del contexto local no requieren la API externa.
