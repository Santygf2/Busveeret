"""Adaptador local de almacenamiento de archivos (compatible con migración a MinIO S3)."""

import hashlib
from pathlib import Path
import re
import uuid

from compartido.dominio.puertos_almacenamiento import (
    ArchivoAlmacenado,
    PuertoAlmacenamientoArchivos,
)


class AdaptadorAlmacenamientoLocal(PuertoAlmacenamientoArchivos):
    """Guarda archivos binarios en el sistema de archivos local y retorna su URL/hash."""

    def __init__(self, directorio_base: str, url_base: str) -> None:
        self._directorio_base = Path(directorio_base)
        self._directorio_base.mkdir(parents=True, exist_ok=True)
        self._url_base = url_base.rstrip("/")

    async def guardar_archivo(
        self,
        contenido: bytes,
        nombre_archivo: str,
        carpeta: str,
        tipo_contenido: str,
    ) -> ArchivoAlmacenado:
        nombre_limpio = re.sub(r"[^a-zA-Z0-9._-]", "_", Path(nombre_archivo).name)
        carpeta_limpia = re.sub(r"[^a-zA-Z0-9/_-]", "_", carpeta).strip("/")
        clave = f"{carpeta_limpia}/{uuid.uuid4().hex}_{nombre_limpio}"

        ruta_destino = self._directorio_base / clave
        ruta_destino.parent.mkdir(parents=True, exist_ok=True)
        ruta_destino.write_bytes(contenido)

        hash_sha256 = hashlib.sha256(contenido).hexdigest()
        url = f"{self._url_base}/{clave}"

        return ArchivoAlmacenado(
            clave=clave,
            url=url,
            hash_sha256=hash_sha256,
            tipo_contenido=tipo_contenido,
            tamano_bytes=len(contenido),
        )

    async def eliminar_archivo(self, clave: str) -> None:
        ruta = self._directorio_base / clave
        if ruta.exists() and ruta.is_file():
            ruta.unlink()
