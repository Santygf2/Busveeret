"""5.1 Pruebas unitarias de reglas de horario (margen 10 min y bloqueo por imposibilidad de finalizar)."""

from datetime import UTC, datetime
import pytest

from servicios.flota_bus_gtfs.aplicacion.casos_uso_pasajero import (
    determinar_umbral_alerta_voz,
)
from servicios.flota_bus_gtfs.dominio.entidades import ConductorBus, TurnoHorario


def _conductor_con_turno_diurno() -> ConductorBus:
    return ConductorBus(
        empresa_id="emp-1",
        cedula="10203040",
        nombre="Pedro Gómez",
        horarios_turno=[TurnoHorario(hora_inicio="06:00", hora_fin="14:00")],
        activo=True,
    )


def test_inicio_permitido_dentro_del_margen_de_10_minutos() -> None:
    conductor = _conductor_con_turno_diurno()
    # 05:52 está a 8 min del inicio de turno (06:00), ruta de 60 min termina a las 06:52 <= 14:00
    ahora = datetime(2026, 12, 16, 5, 52, tzinfo=UTC)
    resultado = conductor.evaluar_inicio_ruta(momento_actual=ahora, duracion_estimada_min=60)

    assert resultado.permitido is True
    assert resultado.fin_turno_en == datetime(2026, 12, 16, 14, 0, tzinfo=UTC)


def test_inicio_bloqueado_antes_del_margen_de_10_minutos() -> None:
    conductor = _conductor_con_turno_diurno()
    # 05:45 está a 15 min antes del inicio (excede margen de 10 min)
    ahora = datetime(2026, 12, 16, 5, 45, tzinfo=UTC)
    resultado = conductor.evaluar_inicio_ruta(momento_actual=ahora, duracion_estimada_min=60)

    assert resultado.permitido is False
    assert resultado.codigo_error == "FUERA_MARGEN_ANTICIPACION"


def test_inicio_bloqueado_por_imposibilidad_de_finalizar_en_turno() -> None:
    conductor = _conductor_con_turno_diurno()
    # Escenario de spec: turno hasta las 14:00, intenta iniciar a las 13:30 una ruta de 50 min -> 14:20 > 14:00
    ahora = datetime(2026, 12, 16, 13, 30, tzinfo=UTC)
    resultado = conductor.evaluar_inicio_ruta(momento_actual=ahora, duracion_estimada_min=50)

    assert resultado.permitido is False
    assert resultado.codigo_error == "TURNO_INSUFICIENTE_PARA_FINALIZAR"


def test_inicio_permitido_exactamente_al_limite_de_finalizacion() -> None:
    conductor = _conductor_con_turno_diurno()
    # 13:10 + 50 min = 14:00 exacto -> permitido
    ahora = datetime(2026, 12, 16, 13, 10, tzinfo=UTC)
    resultado = conductor.evaluar_inicio_ruta(momento_actual=ahora, duracion_estimada_min=50)

    assert resultado.permitido is True


def test_inicio_permitido_en_turno_nocturno_con_margen_10_min() -> None:
    conductor = ConductorBus(
        empresa_id="emp-1",
        cedula="99887766",
        nombre="Ana Díaz",
        horarios_turno=[TurnoHorario(hora_inicio="22:00", hora_fin="06:00")],
        activo=True,
    )
    ahora = datetime(2026, 12, 16, 21, 55, tzinfo=UTC)
    resultado = conductor.evaluar_inicio_ruta(momento_actual=ahora, duracion_estimada_min=45)

    assert resultado.permitido is True
    assert resultado.fin_turno_en == datetime(2026, 12, 17, 6, 0, tzinfo=UTC)


@pytest.mark.parametrize(
    ("eta_minutos", "esperado"),
    [
        (8.5, None),
        (5.0, 5),
        (3.5, 5),
        (3.0, 3),
        (1.8, 3),
        (1.0, 1),
        (0.4, 1),
    ],
)
def test_umbrales_alerta_voz_pregrabada(eta_minutos: float, esperado: int | None) -> None:
    assert determinar_umbral_alerta_voz(eta_minutos) == esperado
