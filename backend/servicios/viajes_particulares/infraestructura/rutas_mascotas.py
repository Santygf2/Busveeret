"""Endpoints REST para registro y consulta de mascotas con carnet de vacunas."""

from fastapi import APIRouter, Depends, File, Form, UploadFile, status

from compartido.dominio.roles import RolUsuario
from compartido.infraestructura.seguridad_jwt import DatosTokenJWT
from servicios.viajes_particulares.aplicacion.mascotas import (
    eliminar_mascota_pasajero,
    listar_mascotas_pasajero,
    obtener_mascota_pasajero,
    registrar_mascota,
)
from servicios.viajes_particulares.dominio.entidades import EspecieMascota, TamanoMascota
from servicios.viajes_particulares.infraestructura.dependencias import (
    ContenedorParticular,
    obtener_contenedor,
    requerir_roles,
)
from servicios.viajes_particulares.infraestructura.esquemas_http import RespuestaMascota

router = APIRouter(prefix="/mascotas", tags=["Mascotas"])


@router.post(
    "",
    response_model=RespuestaMascota,
    status_code=status.HTTP_201_CREATED,
    summary="Registrar mascota con fotografía obligatoria del carnet de vacunas",
)
async def crear_mascota_endpoint(
    nombre: str = Form(..., description="Nombre de la mascota."),
    especie: EspecieMascota = Form(..., description="Especie: perro, gato u otro."),
    raza: str = Form(..., description="Raza de la mascota."),
    tamano: TamanoMascota = Form(..., description="Tamaño: pequeno, mediano o grande."),
    peso_kg: float = Form(..., gt=0, description="Peso aproximado en kilogramos."),
    carnet_vacunas: UploadFile = File(
        ..., description="Fotografía o PDF obligatorio del carnet de vacunas."
    ),
    datos_token: DatosTokenJWT = Depends(
        requerir_roles(RolUsuario.PASAJERO, RolUsuario.CONDUCTOR_PARTICULAR)
    ),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaMascota:
    contenido = await carnet_vacunas.read()
    mascota = await registrar_mascota(
        repo_mascotas=contenedor.repo_mascotas,
        almacenamiento=contenedor.almacenamiento,
        usuario_id=datos_token.usuario_id,
        nombre=nombre,
        especie=especie,
        raza=raza,
        tamano=tamano,
        peso_kg=peso_kg,
        carnet_contenido=contenido,
        carnet_nombre_archivo=carnet_vacunas.filename or "carnet_vacunas.jpg",
        carnet_tipo_contenido=carnet_vacunas.content_type or "image/jpeg",
    )
    return RespuestaMascota.desde_entidad(mascota)


@router.get(
    "",
    response_model=list[RespuestaMascota],
    summary="Listar mascotas registradas por el pasajero autenticado",
)
async def listar_mascotas_endpoint(
    datos_token: DatosTokenJWT = Depends(
        requerir_roles(RolUsuario.PASAJERO, RolUsuario.CONDUCTOR_PARTICULAR)
    ),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> list[RespuestaMascota]:
    mascotas = await listar_mascotas_pasajero(contenedor.repo_mascotas, datos_token.usuario_id)
    return [RespuestaMascota.desde_entidad(m) for m in mascotas]


@router.get(
    "/{mascota_id}",
    response_model=RespuestaMascota,
    summary="Consultar detalle de una mascota del pasajero",
)
async def obtener_mascota_endpoint(
    mascota_id: str,
    datos_token: DatosTokenJWT = Depends(
        requerir_roles(RolUsuario.PASAJERO, RolUsuario.CONDUCTOR_PARTICULAR)
    ),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> RespuestaMascota:
    mascota = await obtener_mascota_pasajero(
        contenedor.repo_mascotas, datos_token.usuario_id, mascota_id
    )
    return RespuestaMascota.desde_entidad(mascota)


@router.delete(
    "/{mascota_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Eliminar una mascota registrada",
)
async def eliminar_mascota_endpoint(
    mascota_id: str,
    datos_token: DatosTokenJWT = Depends(
        requerir_roles(RolUsuario.PASAJERO, RolUsuario.CONDUCTOR_PARTICULAR)
    ),
    contenedor: ContenedorParticular = Depends(obtener_contenedor),
) -> None:
    await eliminar_mascota_pasajero(
        repo_mascotas=contenedor.repo_mascotas,
        almacenamiento=contenedor.almacenamiento,
        usuario_id=datos_token.usuario_id,
        mascota_id=mascota_id,
    )
