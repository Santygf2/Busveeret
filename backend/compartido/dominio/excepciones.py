"""Excepciones de dominio comunes para los microservicios de Busveeret."""


class ErrorDominio(Exception):
    """Excepción base del dominio."""

    def __init__(self, mensaje: str, codigo: str = "ERROR_DOMINIO") -> None:
        super().__init__(mensaje)
        self.mensaje = mensaje
        self.codigo = codigo


class ErrorValidacion(ErrorDominio):
    """Error de validación de reglas de negocio o datos de entrada."""

    def __init__(self, mensaje: str, codigo: str = "ERROR_VALIDACION") -> None:
        super().__init__(mensaje, codigo)


class ErrorAutenticacion(ErrorDominio):
    """Credenciales inválidas, token expirado o revocado."""

    def __init__(self, mensaje: str, codigo: str = "NO_AUTENTICADO") -> None:
        super().__init__(mensaje, codigo)


class ErrorAutorizacion(ErrorDominio):
    """El usuario no tiene permisos o su cuenta/empresa está bloqueada."""

    def __init__(self, mensaje: str, codigo: str = "NO_AUTORIZADO") -> None:
        super().__init__(mensaje, codigo)


class ErrorNoEncontrado(ErrorDominio):
    """Recurso o entidad inexistente."""

    def __init__(self, mensaje: str, codigo: str = "NO_ENCONTRADO") -> None:
        super().__init__(mensaje, codigo)


class ErrorConflicto(ErrorDominio):
    """Conflicto de unicidad o estado (ej. NIT o correo duplicado)."""

    def __init__(self, mensaje: str, codigo: str = "CONFLICTO") -> None:
        super().__init__(mensaje, codigo)


class ErrorIntegracionExterna(ErrorDominio):
    """Error al comunicarse con un proveedor externo (Wompi, OAuth, etc.)."""

    def __init__(self, mensaje: str, codigo: str = "ERROR_INTEGRACION") -> None:
        super().__init__(mensaje, codigo)
