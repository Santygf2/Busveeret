"""Endpoints REST del Asistente de IA acotado a transporte (`/asistente-ia/*`)."""

from fastapi import APIRouter, Depends

from compartido.infraestructura.seguridad_jwt import DatosTokenJWT
from servicios.reportes_chat_ia.aplicacion.asistente_ia import (
    consultar_asistente_transporte,
)
from servicios.reportes_chat_ia.infraestructura.dependencias import (
    ContenedorReportesIA,
    obtener_contenedor,
    obtener_token_actual,
)
from servicios.reportes_chat_ia.infraestructura.esquemas_http import (
    RespuestaConsultaIA,
    SolicitudConsultaIA,
)

router = APIRouter(prefix="/asistente-ia", tags=["Asistente IA de Transporte"])


@router.post(
    "/consultar",
    response_model=RespuestaConsultaIA,
    summary="Consultar al asistente de IA exclusivamente sobre transporte y paradas cercanas",
)
async def consultar_asistente_endpoint(
    cuerpo: SolicitudConsultaIA,
    datos_token: DatosTokenJWT = Depends(obtener_token_actual),
    contenedor: ContenedorReportesIA = Depends(obtener_contenedor),
) -> RespuestaConsultaIA:
    respuesta = await consultar_asistente_transporte(
        repo=contenedor.repo_reportes,
        asistente=contenedor.asistente_ia,
        limitador_tasa=contenedor.limitador_tasa,
        usuario_id=datos_token.usuario_id,
        mensaje=cuerpo.mensaje,
        latitud=cuerpo.latitud,
        longitud=cuerpo.longitud,
        limite_por_minuto=contenedor.configuracion.ia_rate_limit_por_minuto,
    )
    return RespuestaConsultaIA.desde_entidad(respuesta)
