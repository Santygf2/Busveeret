"""Casos de uso de vehículos, publicación y búsqueda de rutas particulares (Módulo 03)."""

import math
from datetime import datetime, timezone
from uuid import uuid4

from compartido.dominio.excepciones import (
    ErrorAutorizacion,
    ErrorConflicto,
    ErrorNoEncontrado,
    ErrorValidacion,
)
from servicios.viajes_particulares.dominio.entidades import (
    EstadoRutaParticular,
    PoliticaMascotas,
    PuntoCoordenada,
    ResultadoBusquedaParticular,
    RutaParticular,
    TipoRutaParticular,
    TipoVehiculoParticular,
    VehiculoParticular,
)
from servicios.viajes_particulares.dominio.puertos import (
    PuertoNotificacionesTiempoReal,
    PuertoRepositorioMascotas,
    PuertoRepositorioParticulares,
)

VELOCIDAD_URBANA_PROMEDIO_KMH = 25.0


def _distancia_haversine_metros(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Calcula la distancia geodésica en metros entre dos coordenadas WGS84."""
    radio_tierra_m = 6_371_000.0
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lon2 - lon1)
    a = (
        math.sin(dphi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda / 2.0) ** 2
    )
    c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(max(0.0, 1.0 - a)))
    return radio_tierra_m * c


def _asegurar_utc(fecha: datetime) -> datetime:
    if fecha.tzinfo is None:
        return fecha.replace(tzinfo=timezone.utc)
    return fecha.astimezone(timezone.utc)


async def _verificar_conductor_aprobado(
    repo: PuertoRepositorioParticulares,
    conductor_id: str,
    vehiculo: VehiculoParticular | None = None,
) -> None:
    """Verifica que el conductor particular esté aprobado por SuperAdmin."""
    estado_usuario = await repo.obtener_estado_aprobacion_conductor(conductor_id)
    if estado_usuario is not None:
        if estado_usuario != "aprobado":
            raise ErrorAutorizacion(
                "Tu perfil de Conductor Particular aún no está aprobado por SuperAdmin.",
                codigo="CONDUCTOR_NO_APROBADO",
            )
    elif vehiculo is not None and vehiculo.estado_aprobacion != "aprobado":
        raise ErrorAutorizacion(
            "El vehículo particular no cuenta con aprobación vigente de SuperAdmin.",
            codigo="VEHICULO_NO_APROBADO",
        )


async def registrar_vehiculo_particular(
    repo: PuertoRepositorioParticulares,
    conductor_id: str,
    placa: str,
    tipo_vehiculo: TipoVehiculoParticular,
    capacidad_total: int,
    foto_url: str,
    nombre_conductor: str,
    foto_conductor_url: str | None = None,
) -> VehiculoParticular:
    """Registra el vehículo de un Conductor Particular aprobado."""
    await _verificar_conductor_aprobado(repo, conductor_id)

    placa_limpia = placa.strip().upper()
    if len(placa_limpia) < 5 or len(placa_limpia) > 10:
        raise ErrorValidacion("La placa del vehículo debe tener entre 5 y 10 caracteres.")
    if capacidad_total < 1 or capacidad_total > 40:
        raise ErrorValidacion("La capacidad total debe estar entre 1 y 40 pasajeros.")

    vehiculo = VehiculoParticular(
        id=str(uuid4()),
        conductor_id=conductor_id,
        placa=placa_limpia,
        tipo_vehiculo=tipo_vehiculo,
        capacidad_total=capacidad_total,
        foto_url=foto_url.strip(),
        nombre_conductor=nombre_conductor.strip(),
        foto_conductor_url=foto_conductor_url.strip() if foto_conductor_url else None,
        estado_aprobacion="aprobado",
        creado_en=datetime.now(timezone.utc),
    )
    return await repo.guardar_vehiculo(vehiculo)


async def publicar_ruta_particular(
    repo: PuertoRepositorioParticulares,
    notificaciones: PuertoNotificacionesTiempoReal,
    conductor_id: str,
    vehiculo_id: str,
    tipo: TipoRutaParticular,
    origen_nombre: str,
    destino_nombre: str,
    coordenadas: list[PuntoCoordenada],
    precio_individual_cop: int,
    capacidad_ofrecida: int,
    politica_mascotas: PoliticaMascotas,
    hora_salida: datetime | None = None,
    ubicacion_inicial: PuntoCoordenada | None = None,
    ahora: datetime | None = None,
) -> RutaParticular:
    """Publica una ruta particular en curso (inmediata) o programada (futura)."""
    vehiculo = await repo.obtener_vehiculo_por_id(vehiculo_id)
    if vehiculo is None:
        raise ErrorNoEncontrado(
            "El vehículo particular seleccionado no existe.",
            codigo="VEHICULO_NO_ENCONTRADO",
        )
    if vehiculo.conductor_id != conductor_id:
        raise ErrorAutorizacion(
            "No puedes publicar una ruta usando un vehículo que no te pertenece.",
            codigo="VEHICULO_NO_AUTORIZADO",
        )
    await _verificar_conductor_aprobado(repo, conductor_id, vehiculo=vehiculo)

    if len(coordenadas) < 2:
        raise ErrorValidacion(
            "El trazado de la ruta debe incluir al menos 2 coordenadas (origen y destino).",
            codigo="TRAZADO_INVALIDO",
        )
    if precio_individual_cop < 0:
        raise ErrorValidacion("El precio individual en COP no puede ser negativo.")
    if capacidad_ofrecida < 1 or capacidad_ofrecida > vehiculo.capacidad_total:
        raise ErrorValidacion(
            f"La capacidad ofrecida ({capacidad_ofrecida}) debe estar entre 1 y la capacidad "
            f"máxima del vehículo ({vehiculo.capacidad_total}).",
            codigo="CAPACIDAD_EXCEDIDA",
        )

    momento_actual = _asegurar_utc(ahora or datetime.now(timezone.utc))
    if tipo == TipoRutaParticular.PROGRAMADA:
        if hora_salida is None:
            raise ErrorValidacion(
                "Las rutas programadas requieren fecha y hora futura de salida.",
                codigo="HORA_SALIDA_REQUERIDA",
            )
        hora_salida_utc = _asegurar_utc(hora_salida)
        if hora_salida_utc <= momento_actual:
            raise ErrorValidacion(
                "La hora de salida de una ruta programada debe ser posterior al momento actual.",
                codigo="HORA_SALIDA_PASADA",
            )
        estado_inicial = EstadoRutaParticular.PROGRAMADA
        punto_actual = None
    else:
        hora_salida_utc = momento_actual
        estado_inicial = EstadoRutaParticular.EN_CURSO
        origen_gps = ubicacion_inicial or coordenadas[0]
        punto_actual = {
            "type": "Point",
            "coordinates": [origen_gps.longitud, origen_gps.latitud],
        }

    geometria_geojson = {
        "type": "LineString",
        "coordinates": [[p.longitud, p.latitud] for p in coordenadas],
    }

    ruta = RutaParticular(
        id=str(uuid4()),
        conductor_id=conductor_id,
        vehiculo_id=vehiculo.id,
        tipo=tipo,
        origen_nombre=origen_nombre.strip(),
        destino_nombre=destino_nombre.strip(),
        hora_salida=hora_salida_utc,
        geometria=geometria_geojson,
        ubicacion_actual=punto_actual,
        precio_individual_cop=precio_individual_cop,
        capacidad_total=capacidad_ofrecida,
        cupos_disponibles=capacidad_ofrecida,
        politica_mascotas=politica_mascotas,
        estado=estado_inicial,
        placa_vehiculo=vehiculo.placa,
        tipo_vehiculo=vehiculo.tipo_vehiculo.value,
        foto_vehiculo_url=vehiculo.foto_url,
        nombre_conductor=vehiculo.nombre_conductor,
        foto_conductor_url=vehiculo.foto_conductor_url,
        creado_en=momento_actual,
        actualizado_en=momento_actual,
    )
    ruta_creada = await repo.crear_ruta(ruta)

    await notificaciones.publicar_evento_ruta(
        ruta_creada.id,
        {
            "evento": "ruta_publicada",
            "ruta_id": ruta_creada.id,
            "estado": ruta_creada.estado.value,
            "cupos_disponibles": ruta_creada.cupos_disponibles,
            "ubicacion_actual": ruta_creada.ubicacion_actual,
        },
    )
    return ruta_creada


async def iniciar_ruta_programada(
    repo: PuertoRepositorioParticulares,
    notificaciones: PuertoNotificacionesTiempoReal,
    conductor_id: str,
    ruta_id: str,
    ubicacion_inicial: PuntoCoordenada | None = None,
) -> RutaParticular:
    """Cambia una ruta programada a estado `en_curso` e inicia transmisión de ubicación."""
    ruta = await repo.obtener_ruta_por_id(ruta_id)
    if ruta is None:
        raise ErrorNoEncontrado("La ruta particular no existe.", codigo="RUTA_NO_ENCONTRADA")
    if ruta.conductor_id != conductor_id:
        raise ErrorAutorizacion("No tienes permisos sobre esta ruta particular.")
    if ruta.estado != EstadoRutaParticular.PROGRAMADA:
        raise ErrorConflicto(
            f"Solo se pueden iniciar rutas en estado 'programada' (actual: '{ruta.estado.value}').",
            codigo="ESTADO_RUTA_INVALIDO",
        )

    actualizada = await repo.actualizar_estado_ruta(ruta_id, EstadoRutaParticular.EN_CURSO)
    assert actualizada is not None

    if ubicacion_inicial is not None:
        actualizada = (
            await repo.actualizar_ubicacion_ruta(
                ruta_id, conductor_id, ubicacion_inicial.latitud, ubicacion_inicial.longitud
            )
            or actualizada
        )
    elif actualizada.geometria.get("coordinates"):
        lon0, lat0 = actualizada.geometria["coordinates"][0]
        actualizada = (
            await repo.actualizar_ubicacion_ruta(ruta_id, conductor_id, lat0, lon0)
            or actualizada
        )

    await notificaciones.publicar_evento_ruta(
        ruta_id,
        {
            "evento": "ruta_iniciada",
            "ruta_id": ruta_id,
            "estado": actualizada.estado.value,
            "ubicacion_actual": actualizada.ubicacion_actual,
            "cupos_disponibles": actualizada.cupos_disponibles,
        },
    )
    return actualizada


async def actualizar_ubicacion_ruta_particular(
    repo: PuertoRepositorioParticulares,
    notificaciones: PuertoNotificacionesTiempoReal,
    conductor_id: str,
    ruta_id: str,
    latitud: float,
    longitud: float,
) -> RutaParticular:
    """Actualiza las coordenadas en tiempo real de una ruta particular en curso."""
    ruta = await repo.obtener_ruta_por_id(ruta_id)
    if ruta is None:
        raise ErrorNoEncontrado("La ruta particular no existe.", codigo="RUTA_NO_ENCONTRADA")
    if ruta.conductor_id != conductor_id:
        raise ErrorAutorizacion("No puedes transmitir ubicación para una ruta de otro conductor.")
    if ruta.estado != EstadoRutaParticular.EN_CURSO:
        raise ErrorConflicto(
            "Solo se puede actualizar la ubicación de una ruta en estado 'en_curso'.",
            codigo="RUTA_NO_EN_CURSO",
        )

    actualizada = await repo.actualizar_ubicacion_ruta(ruta_id, conductor_id, latitud, longitud)
    assert actualizada is not None

    await notificaciones.publicar_evento_ruta(
        ruta_id,
        {
            "evento": "ubicacion_actualizada",
            "ruta_id": ruta_id,
            "latitud": latitud,
            "longitud": longitud,
            "cupos_disponibles": actualizada.cupos_disponibles,
        },
    )
    return actualizada


async def finalizar_ruta_particular(
    repo: PuertoRepositorioParticulares,
    notificaciones: PuertoNotificacionesTiempoReal,
    conductor_id: str,
    ruta_id: str,
) -> tuple[RutaParticular, int]:
    """Finaliza una ruta particular y cierra automáticamente las reservas abiertas."""
    ruta = await repo.obtener_ruta_por_id(ruta_id)
    if ruta is None:
        raise ErrorNoEncontrado("La ruta particular no existe.", codigo="RUTA_NO_ENCONTRADA")
    if ruta.conductor_id != conductor_id:
        raise ErrorAutorizacion("No puedes finalizar una ruta de otro conductor.")
    if ruta.estado in (EstadoRutaParticular.FINALIZADA, EstadoRutaParticular.CANCELADA):
        raise ErrorConflicto("La ruta ya se encuentra cerrada.", codigo="RUTA_YA_CERRADA")

    actualizada = await repo.actualizar_estado_ruta(ruta_id, EstadoRutaParticular.FINALIZADA)
    assert actualizada is not None
    reservas_cerradas = await repo.cerrar_reservas_activas_de_ruta(ruta_id)

    await notificaciones.publicar_evento_ruta(
        ruta_id,
        {
            "evento": "ruta_finalizada",
            "ruta_id": ruta_id,
            "estado": actualizada.estado.value,
            "reservas_cerradas": reservas_cerradas,
        },
    )
    return actualizada, reservas_cerradas


async def buscar_particulares_compatibles(
    repo_particulares: PuertoRepositorioParticulares,
    repo_mascotas: PuertoRepositorioMascotas,
    pasajero_id: str,
    destino_lat: float,
    destino_lon: float,
    cantidad_personas: int = 1,
    lleva_mascota: bool = False,
    mascota_id: str | None = None,
    radio_metros: float = 1500.0,
    tipo: TipoRutaParticular | None = None,
    origen_pasajero_lat: float | None = None,
    origen_pasajero_lon: float | None = None,
) -> list[ResultadoBusquedaParticular]:
    """Busca rutas particulares compatibles por destino, cupos y política de mascotas."""
    if cantidad_personas < 1:
        raise ErrorValidacion("La cantidad de personas debe ser al menos 1.")
    if radio_metros <= 0 or radio_metros > 50_000:
        raise ErrorValidacion("El radio de búsqueda debe estar entre 1 y 50000 metros.")

    mascota_seleccionada = None
    if lleva_mascota:
        if not mascota_id:
            mascotas_usuario = await repo_mascotas.listar_mascotas_por_usuario(pasajero_id)
            if not mascotas_usuario:
                raise ErrorValidacion(
                    "Debes registrar tu mascota con foto del carnet de vacunas antes de viajar con mascota.",
                    codigo="MASCOTA_NO_REGISTRADA",
                )
            raise ErrorValidacion(
                "Debes indicar el identificador de la mascota registrada para filtrar vehículos compatibles.",
                codigo="MASCOTA_ID_REQUERIDO",
            )
        mascota_seleccionada = await repo_mascotas.obtener_mascota_por_id(mascota_id)
        if mascota_seleccionada is None or mascota_seleccionada.usuario_id != pasajero_id:
            raise ErrorValidacion(
                "La mascota indicada no existe en tu perfil. Regístrala con su carnet de vacunas.",
                codigo="MASCOTA_NO_REGISTRADA",
            )
        if not mascota_seleccionada.url_carnet_vacunas:
            raise ErrorValidacion(
                "La mascota debe tener fotografía del carnet de vacunas cargada.",
                codigo="CARNET_VACUNAS_OBLIGATORIO",
            )

    candidatas = await repo_particulares.buscar_rutas_compatibles(
        destino_lat=destino_lat,
        destino_lon=destino_lon,
        radio_metros=radio_metros,
        cantidad_personas=cantidad_personas,
        tipo=tipo,
    )

    resultados: list[ResultadoBusquedaParticular] = []
    for ruta, distancia_m in candidatas:
        if ruta.cupos_disponibles < cantidad_personas:
            continue
        if mascota_seleccionada is not None and not ruta.politica_mascotas.admite_mascota(
            mascota_seleccionada
        ):
            continue

        eta_min: float | None = None
        if ruta.estado == EstadoRutaParticular.EN_CURSO and ruta.ubicacion_actual:
            coords = ruta.ubicacion_actual.get("coordinates") or []
            if len(coords) == 2:
                veh_lon, veh_lat = coords[0], coords[1]
                objetivo_lat = origen_pasajero_lat if origen_pasajero_lat is not None else destino_lat
                objetivo_lon = origen_pasajero_lon if origen_pasajero_lon is not None else destino_lon
                dist_veh_m = _distancia_haversine_metros(veh_lat, veh_lon, objetivo_lat, objetivo_lon)
                velocidad_m_min = (VELOCIDAD_URBANA_PROMEDIO_KMH * 1000.0) / 60.0
                eta_min = round(max(1.0, dist_veh_m / velocidad_m_min), 1)

        resultados.append(
            ResultadoBusquedaParticular(
                ruta=ruta,
                distancia_destino_metros=round(distancia_m, 1),
                eta_minutos=eta_min,
            )
        )

    resultados.sort(key=lambda item: item.distancia_destino_metros)
    return resultados
