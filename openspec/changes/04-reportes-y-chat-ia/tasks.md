# Tasks: Reportes Colaborativos y Chat IA de Transporte

## 1. Dominio y Puertos (FastAPI Hexagonal)
- [ ] 1.1 Definir entidades `ReporteIncidente` y `ConsultaTransporte` en español.
- [ ] 1.2 Definir puertos `PuertoRepositorioReportes`, `PuertoEvaluadorPermanenciaGPS` y `PuertoAsistenteIA`.

## 2. Aplicación (Casos de Uso)
- [ ] 2.1 Implementar publicación inmediata de anomalías reportadas por Conductor de Bus.
- [ ] 2.2 Implementar lógica de validación espacio-temporal (5 minutos en radio <= 30 metros) para reportes de pasajeros.
- [ ] 2.3 Implementar caso de uso de Chat IA que inyecta paradas/rutas cercanas desde MongoDB/GTFS y rechaza temas fuera de transporte.

## 3. Infraestructura y Adaptadores
- [ ] 3.1 Implementar caché de ventana deslizante de posiciones GPS en Redis y cálculo Haversine.
- [ ] 3.2 Implementar `AdaptadorGemini` tras `PuertoAsistenteIA` (extrayendo prompts/flujo de `aplicaciones/`) con rate limiting en Redis.
- [ ] 3.3 Exponer endpoints REST y WebSocket (`/reportes/conductor`, `/reportes/pasajero`, `/asistente-ia/consultar`).

## 4. Flutter UI
- [ ] 4.1 Añadir botón de reporte de anomalías en la vista activa del Conductor de Bus.
- [ ] 4.2 Añadir reporte estilo Waze en la vista del Pasajero (con indicador de validación / alertas visibles en ruta).
- [ ] 4.3 Construir pantalla de Chat IA de transporte en Flutter.

## 5. Verificación
- [ ] 5.1 Pruebas unitarias de la regla 5 min / 30 m (caso positivo detenido, caso negativo por movimiento > 30 m y deriva GPS < 30 m).
- [ ] 5.2 Pruebas de contrato del `PuertoAsistenteIA` verificando rechazo de temas fuera de transporte y respuestas basadas en paradas reales.
