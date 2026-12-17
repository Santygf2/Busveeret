"""Casos de uso de solicitudes, reservas y control atómico de cupos (Módulo 03)."""

from datetime import datetime, timezone
from uuid import uuid4

from compartido.dominio.excepciones import (
    ErrorAutorizacion,
    ErrorConflicto,
    ErrorNoEncontrado,
    ErrorValidacion,
)
from servicios.viajes_particulares.dominio.entidades import (
    EstadoReservaParticular,
    EstadoRutaParticular,
    ReservaParticular,
    RutaParticular,
)
from servicios.viajes_particulares.dominio.puertos import (
    PuertoNotificacionesTiempoReal,
    PuertoRepositorioMascotas,
    PuertoRepositorioParticulares,
)


async def solicitar_reserva_particular(
    repo_particulares: PuertoRepositorioParticulares,
    repo_mascotas: PuertoRepositorioMascotas,
    notificaciones: PuertoNotificacionesTiempoReal,
    pasajero_id: str,
    ruta_id: str,
    cantidad_personas: int,
    lleva_mascota: bool = False,
    mascota_id: str | None = None,
    nota_pasajero: str | None = None,
) -> ReservaParticular:
    """Crea una solicitud de cupos en estado `pendiente` validando mascota y cupos."""
    if cantidad_personas < 1:
        raise ErrorValidacion("Debes solicitar al menos 1 cupo.")

    ruta = await repo_particulares.obtener_ruta_por_id(ruta_id)
    if ruta is None:
        raise ErrorNoEncontrado("La ruta particular no existe.", codigo="RUTA_NO_ENCONTRADA")
    if ruta.estado not in (EstadoRutaParticular.EN_CURSO, EstadoRutaParticular.PROGRAMADA):
        raise ErrorConflicto(
            "La ruta particular ya no acepta nuevas solicitudes.",
            codigo="RUTA_NO_DISPONIBLE",
        )
    if ruta.conductor_id == pasajero_id:
        raise ErrorValidacion(
            "No puedes solicitar cupos en tu propia ruta particular.",
            codigo="AUTO_RESERVA_NO_PERMITIDA",
        )
    if ruta.cupos_disponibles < cantidad_personas:
        raise ErrorConflicto(
            f"La ruta solo tiene {ruta.cupos_disponibles} cupo(s) disponible(s).",
            codigo="CUPOS_INSUFICIENTES",
        )

    mascota_validada_id: str | None = None
    if lleva_mascota:
        if not mascota_id:
            raise ErrorValidacion(
                "Debes registrar una mascota con foto del carnet de vacunas antes de solicitar un viaje con mascota.",
                codigo="MASCOTA_NO_REGISTRADA",
            )
        mascota = await repo_mascotas.obtener_mascota_por_id(mascota_id)
        if mascota is None or mascota.usuario_id != pasajero_id:
            raise ErrorValidacion(
                "La mascota indicada no está registrada en tu perfil. Regístrala primero.",
                codigo="MASCOTA_NO_REGISTRADA",
            )
        if not mascota.url_carnet_vacunas:
            raise ErrorValidacion(
                "La mascota requiere fotografía del carnet de vacunas para abordar.",
                codigo="CARNET_VACUNAS_OBLIGATORIO",
            )
        if not ruta.politica_mascotas.admite_mascota(mascota):
            raise ErrorValidacion(
                "Esta mascota no cumple con la política de mascotas definida por el conductor.",
                codigo="POLITICA_MASCOTAS_NO_COMPATIBLE",
            )
        mascota_validada_id = mascota.id

    ahora = datetime.now(timezone.utc)
    reserva = ReservaParticular(
        id=str(uuid4()),
        ruta_id=ruta.id,
        conductor_id=ruta.conductor_id,
        pasajero_id=pasajero_id,
        cantidad_personas=cantidad_personas,
        lleva_mascota=lleva_mascota,
        mascota_id=mascota_validada_id,
        estado=EstadoReservaParticular.PENDIENTE,
        nota_pasajero=nota_pasajero.strip() if nota_pasajero else None,
        creado_en=ahora,
        actualizado_en=ahora,
    )
    creada = await repo_particulares.crear_reserva(reserva)

    await notificaciones.publicar_evento_usuario(
        ruta.conductor_id,
        {
            "evento": "nueva_solicitud_reserva",
            "reserva_id": creada.id,
            "ruta_id": ruta.id,
            "pasajero_id": pasajero_id,
            "cantidad_personas": cantidad_personas,
            "lleva_mascota": lleva_mascota,
            "mascota_id": mascota_validada_id,
        },
    )
    return creada


async def aceptar_reserva_particular(
    repo_particulares: PuertoRepositorioParticulares,
    notificaciones: PuertoNotificacionesTiempoReal,
    conductor_id: str,
    reserva_id: str,
) -> tuple[ReservaParticular, RutaParticular]:
    """Acepta una solicitud y descuenta atómicamente los cupos sin permitir overbooking."""
    reserva = await repo_particulares.obtener_reserva_por_id(reserva_id)
    if reserva is None:
        raise ErrorNoEncontrado("La reserva solicitada no existe.", codigo="RESERVA_NO_ENCONTRADA")
    if reserva.conductor_id != conductor_id:
        raise ErrorAutorizacion(
            "Solo el conductor de la ruta puede aceptar esta solicitud.",
            codigo="PERMISO_DENEGADO",
        )

    # Paso 1 atómico: asegurar que esta reserva específica solo se acepta una vez.
    reserva_aceptada = await repo_particulares.transicionar_estado_reserva_atomico(
        reserva_id=reserva_id,
        estados_esperados=[EstadoReservaParticular.PENDIENTE],
        nuevo_estado=EstadoReservaParticular.ACEPTADA,
    )
    if reserva_aceptada is None:
        raise ErrorConflicto(
            "La solicitud ya fue procesada y no se encuentra en estado pendiente.",
            codigo="RESERVA_NO_PENDIENTE",
        )

    # Paso 2 atómico: descontar cupos en MongoDB validando cupos_disponibles >= cantidad_personas.
    ruta_actualizada = await repo_particulares.descontar_cupos_atomico(
        ruta_id=reserva.ruta_id,
        cantidad_personas=reserva.cantidad_personas,
    )
    if ruta_actualizada is None:
        # Compensación inmediata si otro hilo/petición agotó el último cupo.
        await repo_particulares.transicionar_estado_reserva_atomico(
            reserva_id=reserva_id,
            estados_esperados=[EstadoReservaParticular.ACEPTADA],
            nuevo_estado=EstadoReservaParticular.PENDIENTE,
        )
        raise ErrorConflicto(
            "No hay cupos disponibles suficientes para aceptar esta solicitud.",
            codigo="CUPOS_INSUFICIENTES",
        )

    await notificaciones.publicar_evento_usuario(
        reserva.pasajero_id,
        {
            "evento": "reserva_aceptada",
            "reserva_id": reserva_aceptada.id,
            "ruta_id": ruta_actualizada.id,
            "cupos_disponibles_ruta": ruta_actualizada.cupos_disponibles,
        },
    )
    await notificaciones.publicar_evento_ruta(
        ruta_actualizada.id,
        {
            "evento": "cupos_actualizados",
            "ruta_id": ruta_actualizada.id,
            "cupos_disponibles": ruta_actualizada.cupos_disponibles,
        },
    )
    return reserva_aceptada, ruta_actualizada


async def rechazar_reserva_particular(
    repo_particulares: PuertoRepositorioParticulares,
    notificaciones: PuertoNotificacionesTiempoReal,
    conductor_id: str,
    reserva_id: str,
) -> ReservaParticular:
    """Rechaza una solicitud pendiente sin modificar los cupos disponibles."""
    reserva = await repo_particulares.obtener_reserva_por_id(reserva_id)
    if reserva is None:
        raise ErrorNoEncontrado("La reserva solicitada no existe.", codigo="RESERVA_NO_ENCONTRADA")
    if reserva.conductor_id != conductor_id:
        raise ErrorAutorizacion("Solo el conductor de la ruta puede rechazar esta solicitud.")

    rechazada = await repo_particulares.transicionar_estado_reserva_atomico(
        reserva_id=reserva_id,
        estados_esperados=[EstadoReservaParticular.PENDIENTE],
        nuevo_estado=EstadoReservaParticular.RECHAZADA,
    )
    if rechazada is None:
        raise ErrorConflicto(
            "Solo se pueden rechazar solicitudes en estado pendiente.",
            codigo="RESERVA_NO_PENDIENTE",
        )

    await notificaciones.publicar_evento_usuario(
        reserva.pasajero_id,
        {
            "evento": "reserva_rechazada",
            "reserva_id": rechazada.id,
            "ruta_id": rechazada.ruta_id,
        },
    )
    return rechazada


async def cancelar_reserva_particular(
    repo_particulares: PuertoRepositorioParticulares,
    notificaciones: PuertoNotificacionesTiempoReal,
    usuario_id: str,
    reserva_id: str,
) -> tuple[ReservaParticular, RutaParticular | None]:
    """Cancela una reserva (pasajero o conductor) y libera cupos atómicamente si estaba aceptada."""
    reserva = await repo_particulares.obtener_reserva_por_id(reserva_id)
    if reserva is None:
        raise ErrorNoEncontrado("La reserva solicitada no existe.", codigo="RESERVA_NO_ENCONTRADA")
    if usuario_id not in (reserva.pasajero_id, reserva.conductor_id):
        raise ErrorAutorizacion("No tienes permisos para cancelar esta reserva.")

    if reserva.estado == EstadoReservaParticular.PENDIENTE:
        cancelada = await repo_particulares.transicionar_estado_reserva_atomico(
            reserva_id=reserva_id,
            estados_esperados=[EstadoReservaParticular.PENDIENTE],
            nuevo_estado=EstadoReservaParticular.CANCELADA,
        )
        if cancelada is None:
            raise ErrorConflicto("La reserva cambió de estado antes de cancelarse.")
        ruta_actualizada = await repo_particulares.obtener_ruta_por_id(reserva.ruta_id)
    elif reserva.estado == EstadoReservaParticular.ACEPTADA:
        cancelada = await repo_particulares.transicionar_estado_reserva_atomico(
            reserva_id=reserva_id,
            estados_esperados=[EstadoReservaParticular.ACEPTADA],
            nuevo_estado=EstadoReservaParticular.CANCELADA,
        )
        if cancelada is None:
            raise ErrorConflicto("La reserva ya fue cancelada o completada.")
        ruta_actualizada = await repo_particulares.liberar_cupos_atomico(
            ruta_id=reserva.ruta_id,
            cantidad_personas=reserva.cantidad_personas,
        )
    else:
        raise ErrorConflicto(
            f"No se puede cancelar una reserva en estado '{reserva.estado.value}'.",
            codigo="ESTADO_RESERVA_INVALIDO",
        )

    destinatario = (
        reserva.conductor_id if usuario_id == reserva.pasajero_id else reserva.pasajero_id
    )
    await notificaciones.publicar_evento_usuario(
        destinatario,
        {
            "evento": "reserva_cancelada",
            "reserva_id": cancelada.id,
            "ruta_id": cancelada.ruta_id,
            "cancelado_por": usuario_id,
        },
    )
    if ruta_actualizada is not None:
        await notificaciones.publicar_evento_ruta(
            ruta_actualizada.id,
            {
                "evento": "cupos_actualizados",
                "ruta_id": ruta_actualizada.id,
                "cupos_disponibles": ruta_actualizada.cupos_disponibles,
            },
        )
    return cancelada, ruta_actualizada


async def registrar_descenso_pasajero(
    repo_particulares: PuertoRepositorioParticulares,
    notificaciones: PuertoNotificacionesTiempoReal,
    conductor_id: str,
    reserva_id: str,
) -> tuple[ReservaParticular, RutaParticular | None]:
    """Marca al pasajero como completado/descendido y libera sus cupos atómicamente."""
    reserva = await repo_particulares.obtener_reserva_por_id(reserva_id)
    if reserva is None:
        raise ErrorNoEncontrado("La reserva solicitada no existe.", codigo="RESERVA_NO_ENCONTRADA")
    if reserva.conductor_id != conductor_id:
        raise ErrorAutorizacion("Solo el conductor de la ruta puede registrar el descenso.")

    completada = await repo_particulares.transicionar_estado_reserva_atomico(
        reserva_id=reserva_id,
        estados_esperados=[EstadoReservaParticular.ACEPTADA],
        nuevo_estado=EstadoReservaParticular.COMPLETADA,
    )
    if completada is None:
        raise ErrorConflicto(
            "Solo se puede registrar el descenso de una reserva en estado 'aceptada'.",
            codigo="RESERVA_NO_ACEPTADA",
        )

    ruta_actualizada = await repo_particulares.liberar_cupos_atomico(
        ruta_id=reserva.ruta_id,
        cantidad_personas=reserva.cantidad_personas,
    )

    await notificaciones.publicar_evento_usuario(
        reserva.pasajero_id,
        {
            "evento": "descenso_registrado",
            "reserva_id": completada.id,
            "ruta_id": completada.ruta_id,
        },
    )
    if ruta_actualizada is not None:
        await notificaciones.publicar_evento_ruta(
            ruta_actualizada.id,
            {
                "evento": "cupos_actualizados",
                "ruta_id": ruta_actualizada.id,
                "cupos_disponibles": ruta_actualizada.cupos_disponibles,
            },
        )
    return completada, ruta_actualizada
