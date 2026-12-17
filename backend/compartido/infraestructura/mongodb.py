"""Gestión de conexión asíncrona a MongoDB mediante Motor."""

from typing import Any
from motor.motor_asyncio import AsyncIOMotorClient, AsyncIOMotorDatabase


class ConexionMongoDB:
    """Administra el ciclo de vida del cliente Motor de MongoDB."""

    def __init__(self, uri: str, nombre_base_datos: str) -> None:
        self._uri = uri
        self._nombre_base_datos = nombre_base_datos
        self._cliente: Any = None
        self._base_datos: Any = None

    def conectar(self) -> AsyncIOMotorDatabase:
        """Inicializa el cliente Motor si aún no está conectado."""
        if self._cliente is None:
            self._cliente = AsyncIOMotorClient(self._uri)
            self._base_datos = self._cliente[self._nombre_base_datos]
        return self._base_datos

    def usar_base_datos_externa(self, base_datos: Any) -> None:
        """Permite inyectar una base de datos (ej. mongomock-motor en pruebas)."""
        self._base_datos = base_datos

    @property
    def base_datos(self) -> AsyncIOMotorDatabase:
        if self._base_datos is None:
            return self.conectar()
        return self._base_datos

    def cerrar(self) -> None:
        """Cierra la conexión con MongoDB."""
        if self._cliente is not None:
            self._cliente.close()
            self._cliente = None
            self._base_datos = None
