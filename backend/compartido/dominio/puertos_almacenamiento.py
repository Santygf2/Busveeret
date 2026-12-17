"""Puerto hexagonal compartido para almacenamiento de archivos (certificados, fotos, carnets)."""

from abc import ABC, abstractmethod
from dataclasses import dataclass


@dataclass(frozen=True)
class ArchivoAlmacenado:
    """Metadatos retornados tras guardar un archivo binario fuera de MongoDB."""

    clave: str
    url: str
    hash_sha256: str
    tipo_contenido: str
    tamano_bytes: int


class PuertoAlmacenamientoArchivos(ABC):
    """Contrato para almacenamiento desacoplado (Local, MinIO/S3)."""

    @abstractmethod
    async def guardar_archivo(
        self,
        contenido: bytes,
        nombre_archivo: str,
        carpeta: str,
        tipo_contenido: str,
    ) -> ArchivoAlmacenado:
        """Persiste un archivo y retorna su URL, clave y hash SHA-256."""

    @abstractmethod
    async def eliminar_archivo(self, clave: str) -> None:
        """Elimina un archivo previamente almacenado por su clave."""
