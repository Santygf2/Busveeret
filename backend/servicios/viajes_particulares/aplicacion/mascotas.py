"""Casos de uso de registro y consulta de mascotas del pasajero (Módulo 03)."""

from datetime import datetime, timezone
from uuid import uuid4

from compartido.dominio.excepciones import (
    ErrorAutorizacion,
    ErrorNoEncontrado,
    ErrorValidacion,
)
from compartido.dominio.puertos_almacenamiento import PuertoAlmacenamientoArchivos
from servicios.viajes_particulares.dominio.entidades import (
    EspecieMascota,
    Mascota,
    TamanoMascota,
)
from servicios.viajes_particulares.dominio.puertos import PuertoRepositorioMascotas

TIPOS_CONTENIDO_CARNET_PERMITIDOS = {
    "image/jpeg",
    "image/jpg",
    "image/png",
    "image/webp",
    "application/pdf",
}
TAMANO_MAXIMO_CARNET_BYTES = 10 * 1024 * 1024  # 10 MB


async def registrar_mascota(
    repo_mascotas: PuertoRepositorioMascotas,
    almacenamiento: PuertoAlmacenamientoArchivos,
    usuario_id: str,
    nombre: str,
    especie: EspecieMascota,
    raza: str,
    tamano: TamanoMascota,
    peso_kg: float,
    carnet_contenido: bytes,
    carnet_nombre_archivo: str,
    carnet_tipo_contenido: str,
) -> Mascota:
    """Registra una mascota validando la fotografía obligatoria del carnet de vacunas."""
    if not nombre or len(nombre.strip()) < 1:
        raise ErrorValidacion("El nombre de la mascota es obligatorio.", codigo="NOMBRE_INVALIDO")
    if not raza or len(raza.strip()) < 2:
        raise ErrorValidacion("La raza de la mascota es obligatoria.", codigo="RAZA_INVALIDA")
    if peso_kg <= 0 or peso_kg > 120:
        raise ErrorValidacion(
            "El peso de la mascota debe ser mayor a 0 kg y menor o igual a 120 kg.",
            codigo="PESO_INVALIDO",
        )
    if not carnet_contenido:
        raise ErrorValidacion(
            "La fotografía del carnet de vacunas es obligatoria para registrar la mascota.",
            codigo="CARNET_VACUNAS_OBLIGATORIO",
        )
    if len(carnet_contenido) > TAMANO_MAXIMO_CARNET_BYTES:
        raise ErrorValidacion(
            "El archivo del carnet de vacunas supera el límite permitido de 10 MB.",
            codigo="CARNET_DEMASIADO_GRANDE",
        )
    tipo_normalizado = (carnet_tipo_contenido or "").lower().strip()
    if tipo_normalizado not in TIPOS_CONTENIDO_CARNET_PERMITIDOS:
        raise ErrorValidacion(
            "Formato de carnet de vacunas no soportado. Usa JPG, PNG, WEBP o PDF.",
            codigo="FORMATO_CARNET_INVALIDO",
        )

    archivo = await almacenamiento.guardar_archivo(
        contenido=carnet_contenido,
        nombre_archivo=carnet_nombre_archivo or "carnet_vacunas.jpg",
        carpeta=f"carnets_mascotas/{usuario_id}",
        tipo_contenido=tipo_normalizado,
    )

    mascota = Mascota(
        id=str(uuid4()),
        usuario_id=usuario_id,
        nombre=nombre.strip(),
        especie=especie,
        raza=raza.strip(),
        tamano=tamano,
        peso_kg=round(float(peso_kg), 2),
        url_carnet_vacunas=archivo.url,
        clave_carnet_vacunas=archivo.clave,
        creado_en=datetime.now(timezone.utc),
    )
    return await repo_mascotas.crear_mascota(mascota)


async def listar_mascotas_pasajero(
    repo_mascotas: PuertoRepositorioMascotas,
    usuario_id: str,
) -> list[Mascota]:
    """Retorna todas las mascotas registradas por el pasajero autenticado."""
    return await repo_mascotas.listar_mascotas_por_usuario(usuario_id)


async def obtener_mascota_pasajero(
    repo_mascotas: PuertoRepositorioMascotas,
    usuario_id: str,
    mascota_id: str,
) -> Mascota:
    """Obtiene el detalle de una mascota verificando que pertenezca al pasajero."""
    mascota = await repo_mascotas.obtener_mascota_por_id(mascota_id)
    if mascota is None:
        raise ErrorNoEncontrado("La mascota solicitada no existe.", codigo="MASCOTA_NO_ENCONTRADA")
    if mascota.usuario_id != usuario_id:
        raise ErrorAutorizacion(
            "No tienes permisos para consultar una mascota de otro usuario.",
            codigo="MASCOTA_NO_AUTORIZADA",
        )
    return mascota


async def eliminar_mascota_pasajero(
    repo_mascotas: PuertoRepositorioMascotas,
    almacenamiento: PuertoAlmacenamientoArchivos,
    usuario_id: str,
    mascota_id: str,
) -> None:
    """Elimina una mascota del pasajero y su archivo del carnet de vacunas."""
    mascota = await obtener_mascota_pasajero(repo_mascotas, usuario_id, mascota_id)
    eliminada = await repo_mascotas.eliminar_mascota(mascota_id, usuario_id)
    if not eliminada:
        raise ErrorNoEncontrado("No se encontró la mascota a eliminar.", codigo="MASCOTA_NO_ENCONTRADA")
    if mascota.clave_carnet_vacunas:
        await almacenamiento.eliminar_archivo(mascota.clave_carnet_vacunas)
