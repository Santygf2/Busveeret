"""Pruebas unitarias de dominio y política de mascotas del Módulo 03."""

from datetime import datetime, timezone

import pytest

from compartido.dominio.excepciones import ErrorValidacion
from compartido.infraestructura.almacenamiento_local import AdaptadorAlmacenamientoLocal
from servicios.viajes_particulares.aplicacion.mascotas import registrar_mascota
from servicios.viajes_particulares.dominio.entidades import (
    EspecieMascota,
    Mascota,
    PoliticaMascotas,
    TamanoMascota,
)
from servicios.viajes_particulares.dominio.puertos import PuertoRepositorioMascotas


class _RepoMascotasMemoria(PuertoRepositorioMascotas):
    def __init__(self) -> None:
        self.datos: dict[str, Mascota] = {}

    async def crear_mascota(self, mascota: Mascota) -> Mascota:
        self.datos[mascota.id] = mascota
        return mascota

    async def obtener_mascota_por_id(self, mascota_id: str) -> Mascota | None:
        return self.datos.get(mascota_id)

    async def listar_mascotas_por_usuario(self, usuario_id: str) -> list[Mascota]:
        return [m for m in self.datos.values() if m.usuario_id == usuario_id]

    async def eliminar_mascota(self, mascota_id: str, usuario_id: str) -> bool:
        m = self.datos.get(mascota_id)
        if m and m.usuario_id == usuario_id:
            del self.datos[mascota_id]
            return True
        return False


def _crear_mascota(especie: EspecieMascota, tamano: TamanoMascota) -> Mascota:
    return Mascota(
        id="m-1",
        usuario_id="u-1",
        nombre="Toby",
        especie=especie,
        raza="Criollo",
        tamano=tamano,
        peso_kg=8.5,
        url_carnet_vacunas="http://localhost:8003/archivos/carnet.jpg",
        creado_en=datetime.now(timezone.utc),
    )


def test_politica_no_acepta_mascotas_rechaza_todas() -> None:
    politica = PoliticaMascotas(acepta_mascotas=False)
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.PERRO, TamanoMascota.PEQUENO)) is False
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.GATO, TamanoMascota.PEQUENO)) is False


def test_politica_solo_perros_pequenos() -> None:
    politica = PoliticaMascotas(
        acepta_mascotas=True,
        especies_permitidas=[EspecieMascota.PERRO],
        tamano_maximo=TamanoMascota.PEQUENO,
    )
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.PERRO, TamanoMascota.PEQUENO)) is True
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.PERRO, TamanoMascota.MEDIANO)) is False
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.PERRO, TamanoMascota.GRANDE)) is False
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.GATO, TamanoMascota.PEQUENO)) is False


def test_politica_perros_y_gatos_hasta_mediano() -> None:
    politica = PoliticaMascotas(
        acepta_mascotas=True,
        especies_permitidas=[EspecieMascota.PERRO, EspecieMascota.GATO],
        tamano_maximo=TamanoMascota.MEDIANO,
    )
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.GATO, TamanoMascota.PEQUENO)) is True
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.PERRO, TamanoMascota.MEDIANO)) is True
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.PERRO, TamanoMascota.GRANDE)) is False
    assert politica.admite_mascota(_crear_mascota(EspecieMascota.OTRO, TamanoMascota.PEQUENO)) is False


@pytest.mark.asyncio
async def test_registrar_mascota_exige_carnet_vacunas_valido(tmp_path) -> None:
    repo = _RepoMascotasMemoria()
    almacenamiento = AdaptadorAlmacenamientoLocal(
        directorio_base=str(tmp_path), url_base="http://localhost:8003/archivos"
    )

    with pytest.raises(ErrorValidacion) as exc_vacio:
        await registrar_mascota(
            repo_mascotas=repo,
            almacenamiento=almacenamiento,
            usuario_id="pas-1",
            nombre="Luna",
            especie=EspecieMascota.GATO,
            raza="Siamés",
            tamano=TamanoMascota.PEQUENO,
            peso_kg=4.2,
            carnet_contenido=b"",
            carnet_nombre_archivo="carnet.jpg",
            carnet_tipo_contenido="image/jpeg",
        )
    assert exc_vacio.value.codigo == "CARNET_VACUNAS_OBLIGATORIO"

    with pytest.raises(ErrorValidacion) as exc_tipo:
        await registrar_mascota(
            repo_mascotas=repo,
            almacenamiento=almacenamiento,
            usuario_id="pas-1",
            nombre="Luna",
            especie=EspecieMascota.GATO,
            raza="Siamés",
            tamano=TamanoMascota.PEQUENO,
            peso_kg=4.2,
            carnet_contenido=b"contenido",
            carnet_nombre_archivo="carnet.exe",
            carnet_tipo_contenido="application/octet-stream",
        )
    assert exc_tipo.value.codigo == "FORMATO_CARNET_INVALIDO"

    mascota = await registrar_mascota(
        repo_mascotas=repo,
        almacenamiento=almacenamiento,
        usuario_id="pas-1",
        nombre="Luna",
        especie=EspecieMascota.GATO,
        raza="Siamés",
        tamano=TamanoMascota.PEQUENO,
        peso_kg=4.2,
        carnet_contenido=b"\xff\xd8\xff\xe0fake-jpeg-bytes",
        carnet_nombre_archivo="carnet_luna.jpg",
        carnet_tipo_contenido="image/jpeg",
    )
    assert mascota.url_carnet_vacunas.startswith("http://localhost:8003/archivos/")
    assert len(await repo.listar_mascotas_por_usuario("pas-1")) == 1
