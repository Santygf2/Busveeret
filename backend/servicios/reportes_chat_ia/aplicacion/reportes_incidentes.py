"""Casos de uso de reportes de anomalías de conductor y reportes Waze (5 min / 30 m)."""

from datetime import datetime, timezone
from uuid import uuid4

from compartido.dominio.excepciones import ErrorValidacion
from servicios.reportes_chat_ia.dominio.entidades import (
    DURACION_MINIMA_PERMANENCIA_SEGUNDOS,
    RADIO_EXPIRACION_REANUDACION_METROS,
    RADIO_MAXIMO_PERMANENCIA_METROS,
    EstadoReporte,
    OrigenReporte,
    PuntoGPS,
    ReporteIncidente,
    TipoIncidenteConductor,
    TipoIncidentePasajero,
    distancia_haversine_metros,
)
from servicios.reportes_chat_ia.dominio.puertos import (
    PuertoDifusorReportes,
    PuertoEvaluadorPermanenciaGPS,
    PuertoRepositorioReportes,
)


def _serializar_evento_alerta(reporte: ReporteIncidente, tipo_evento: str) -> dict[str, object]:
    return {
        "evento": tipo_evento,
        "reporte_id": reporte.id,
        "viaje_bus_id": reporte.viaje_bus_id,
        "ruta_id": reporte.ruta_id,
        "empresa_id": reporte.empresa_id,
        "origen": reporte.origen.value,
        "tipo_incidente": reporte.tipo_incidente,
        "descripcion": reporte.descripcion,
        "latitud": reporte.latitud,
        "longitud": reporte.longitud,
        "estado": reporte.estado.value,
        "activado_en": reporte.activado_en.isoformat() if reporte.activado_en else None,
    }


async def reportar_anomalia_conductor(
    repo: PuertoRepositorioReportes,
    difusor: PuertoDifusorReportes,
    conductor_id: str,
    empresa_id: str | None,
    viaje_bus_id: str,
    ruta_id: str,
    tipo_incidente: TipoIncidenteConductor,
    latitud: float,
    longitud: float,
    descripcion: str | None = None,
) -> ReporteIncidente:
    """Publica inmediatamente una anomalía reportada por el Conductor de Bus como `activo`."""
    if not viaje_bus_id.strip() or not ruta_id.strip():
        raise ErrorValidacion("Se requieren los identificadores del viaje y la ruta activa.")

    ahora = datetime.now(timezone.utc)
    reporte = ReporteIncidente(
        id=str(uuid4()),
        viaje_bus_id=viaje_bus_id.strip(),
        ruta_id=ruta_id.strip(),
        empresa_id=empresa_id,
        usuario_id=conductor_id,
        origen=OrigenReporte.CONDUCTOR_BUS,
        tipo_incidente=tipo_incidente.value,
        descripcion=descripcion.strip() if descripcion else None,
        latitud=latitud,
        longitud=longitud,
        estado=EstadoReporte.ACTIVO,
        motivo_resolucion="Publicado inmediatamente por Conductor de Bus.",
        creado_en=ahora,
        actualizado_en=ahora,
        activado_en=ahora,
    )
    creado = await repo.crear_reporte(reporte)

    evento = _serializar_evento_alerta(creado, "alerta_incidente_activa")
    await difusor.publicar_alerta_ruta(creado.ruta_id, evento)
    if creado.empresa_id:
        await difusor.publicar_alerta_empresa(creado.empresa_id, evento)
    return creado


async def reportar_incidente_pasajero(
    repo: PuertoRepositorioReportes,
    evaluador_gps: PuertoEvaluadorPermanenciaGPS,
    difusor: PuertoDifusorReportes,
    pasajero_id: str,
    viaje_bus_id: str,
    ruta_id: str,
    tipo_incidente: TipoIncidentePasajero,
    latitud: float,
    longitud: float,
    descripcion: str | None = None,
    ahora: datetime | None = None,
) -> ReporteIncidente:
    """Recibe un reporte colaborativo de pasajero y aplica la regla 5 min / <= 30 m."""
    if not viaje_bus_id.strip() or not ruta_id.strip():
        raise ErrorValidacion("Se requieren los identificadores del viaje y la ruta del bus.")

    momento = ahora or datetime.now(timezone.utc)
    evaluacion = await evaluador_gps.evaluar_permanencia(
        viaje_bus_id=viaje_bus_id.strip(),
        punto_anclaje=None,
        duracion_minima_segundos=DURACION_MINIMA_PERMANENCIA_SEGUNDOS,
        radio_maximo_metros=RADIO_MAXIMO_PERMANENCIA_METROS,
    )

    if evaluacion.cumple_permanencia:
        estado_inicial = EstadoReporte.ACTIVO
        activado_en: datetime | None = momento
        motivo = f"Validación retrospectiva exitosa: {evaluacion.motivo}"
    else:
        estado_inicial = EstadoReporte.PENDIENTE_VALIDACION
        activado_en = None
        motivo = f"En espera de validación 5 min / 30 m: {evaluacion.motivo}"

    reporte = ReporteIncidente(
        id=str(uuid4()),
        viaje_bus_id=viaje_bus_id.strip(),
        ruta_id=ruta_id.strip(),
        empresa_id=None,
        usuario_id=pasajero_id,
        origen=OrigenReporte.PASAJERO,
        tipo_incidente=tipo_incidente.value,
        descripcion=descripcion.strip() if descripcion else None,
        latitud=latitud,
        longitud=longitud,
        estado=estado_inicial,
        motivo_resolucion=motivo,
        creado_en=momento,
        actualizado_en=momento,
        activado_en=activado_en,
    )
    creado = await repo.crear_reporte(reporte)

    if creado.estado == EstadoReporte.ACTIVO:
        await difusor.publicar_alerta_ruta(
            creado.ruta_id,
            _serializar_evento_alerta(creado, "alerta_incidente_activa"),
        )
    return creado


async def procesar_posicion_y_reevaluar_reportes(
    repo: PuertoRepositorioReportes,
    evaluador_gps: PuertoEvaluadorPermanenciaGPS,
    difusor: PuertoDifusorReportes,
    viaje_bus_id: str,
    latitud: float,
    longitud: float,
    registrado_en: datetime | None = None,
) -> dict[str, int]:
    """Registra una nueva posición GPS en Redis y reevalúa reportes pendientes y activos."""
    momento = registrado_en or datetime.now(timezone.utc)
    punto_actual = PuntoGPS(latitud=latitud, longitud=longitud, registrado_en=momento)
    await evaluador_gps.registrar_posicion_bus(viaje_bus_id, punto_actual)

    activados = 0
    descartados = 0
    expirados = 0

    pendientes = await repo.listar_reportes_pendientes_viaje(viaje_bus_id)
    for rep in pendientes:
        ancla = PuntoGPS(
            latitud=rep.latitud,
            longitud=rep.longitud,
            registrado_en=rep.creado_en,
        )
        resultado = await evaluador_gps.evaluar_permanencia(
            viaje_bus_id=viaje_bus_id,
            punto_anclaje=ancla,
            duracion_minima_segundos=DURACION_MINIMA_PERMANENCIA_SEGUNDOS,
            radio_maximo_metros=RADIO_MAXIMO_PERMANENCIA_METROS,
        )
        if resultado.desplazamiento_excedido:
            await repo.actualizar_estado_reporte(
                rep.id,
                EstadoReporte.DESCARTADO,
                motivo_resolucion=resultado.motivo,
            )
            descartados += 1
        elif resultado.cumple_permanencia:
            actualizado = await repo.actualizar_estado_reporte(
                rep.id,
                EstadoReporte.ACTIVO,
                motivo_resolucion=resultado.motivo,
                activado_en=momento,
            )
            activados += 1
            if actualizado is not None:
                await difusor.publicar_alerta_ruta(
                    actualizado.ruta_id,
                    _serializar_evento_alerta(actualizado, "alerta_incidente_activa"),
                )

    activos_pasajero = await repo.listar_reportes_activos_pasajero_viaje(viaje_bus_id)
    for rep in activos_pasajero:
        distancia = distancia_haversine_metros(rep.latitud, rep.longitud, latitud, longitud)
        if distancia > RADIO_EXPIRACION_REANUDACION_METROS:
            expirado = await repo.actualizar_estado_reporte(
                rep.id,
                EstadoReporte.EXPIRADO,
                motivo_resolucion=(
                    f"Bus reanudó marcha ({distancia:.1f} m > "
                    f"{RADIO_EXPIRACION_REANUDACION_METROS:.0f} m)."
                ),
            )
            expirados += 1
            if expirado is not None:
                await difusor.publicar_alerta_ruta(
                    expirado.ruta_id,
                    _serializar_evento_alerta(expirado, "alerta_incidente_expirada"),
                )

    return {"activados": activados, "descartados": descartados, "expirados": expirados}
