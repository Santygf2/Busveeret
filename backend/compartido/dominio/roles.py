"""Enumeraciones de roles y estados compartidos en Busveeret."""

from enum import StrEnum


class RolUsuario(StrEnum):
    """Roles soportados dentro de la aplicación unificada Busveeret."""

    PASAJERO = "pasajero"
    CONDUCTOR_PARTICULAR = "conductor_particular"
    CONDUCTOR_BUS = "conductor_bus"
    ADMIN_EMPRESA = "admin_empresa"
    SUPERADMIN = "superadmin"


class EstadoConductorParticular(StrEnum):
    """Estado de habilitación de un usuario para operar como Conductor Particular."""

    NO_SOLICITADO = "no_solicitado"
    PENDIENTE = "pendiente"
    APROBADO = "aprobado"
    RECHAZADO = "rechazado"


class EstadoSuscripcionEmpresa(StrEnum):
    """Estado operativo y de suscripción Wompi de una empresa de bus."""

    PENDIENTE_PAGO = "pendiente_pago"
    ACTIVA = "activa"
    VENCIDA = "vencida"
    SUSPENDIDA = "suspendida"


class EstadoSolicitudAprobacion(StrEnum):
    """Estado de una solicitud de revisión documental ante SuperAdmin."""

    PENDIENTE = "pendiente"
    APROBADA = "aprobada"
    RECHAZADA = "rechazada"
