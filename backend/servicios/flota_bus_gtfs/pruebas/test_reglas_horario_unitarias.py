"""5.1 Pruebas unitarias de reglas de horario (margen 10 min y bloqueo por imposibilidad de finalizar)."""

from datetime import UTC, datetime
import pytest

from servicios.flota_bus_gtfs.aplicacion.casos_uso_pasajero import (
    determinar_umbral_alerta_voz,
)
from servicios.flota_bus_gtfs.dominio.entidades import (
    ZONA_HORARIA_COLOMBIA,
    ConductorBus,
    TurnoHorario,
)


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
    ahora = datetime(2026, 12, 16, 5, 52, tzinfo=ZONA_HORARIA_COLOMBIA)
    resultado = conductor.evaluar_inicio_ruta(momento_actual=ahora, duracion_estimada_min=60)

    assert resultado.permitido is True
    assert resultado.fin_turno_en == datetime(2026, 12, 16, 14, 0, tzinfo=ZONA_HORARIA_COLOMBIA)


def test_inicio_bloqueado_antes_del_margen_de_10_minutos() -> None:
    conductor = _conductor_con_turno_diurno()
    # 05:45 está a 15 min antes del inicio (excede margen de 10 min)
    ahora = datetime(2026, 12, 16, 5, 45, tzinfo=ZONA_HORARIA_COLOMBIA)
    resultado = conductor.evaluar_inicio_ruta(momento_actual=ahora, duracion_estimada_min=60)

    assert resultado.permitido is False
    assert resultado.codigo_error == "FUERA_MARGEN_ANTICIPACION"


def test_inicio_bloqueado_por_imposibilidad_de_finalizar_en_turno() -> None:
    conductor = _conductor_con_turno_diurno()
    # Escenario de spec: turno hasta las 14:00, intenta iniciar a las 13:30 una ruta de 50 min -> 14:20 > 14:00
    ahora = datetime(2026, 12, 16, 13, 30, tzinfo=ZONA_HORARIA_COLOMBIA)
    resultado = conductor.evaluar_inicio_ruta(momento_actual=ahora, duracion_estimada_min=50)

    assert resultado.permitido is False
    assert resultado.codigo_error == "TURNO_INSUFICIENTE_PARA_FINALIZAR"


def test_inicio_permitido_exactamente_al_limite_de_finalizacion() -> None:
    conductor = _conductor_con_turno_diurno()
    # 13:10 + 50 min = 14:00 exacto -> permitido
    ahora = datetime(2026, 12, 16, 13, 10, tzinfo=ZONA_HORARIA_COLOMBIA)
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
    ahora = datetime(2026, 12, 16, 21, 55, tzinfo=ZONA_HORARIA_COLOMBIA)
    resultado = conductor.evaluar_inicio_ruta(momento_actual=ahora, duracion_estimada_min=45)

    assert resultado.permitido is True
    assert resultado.fin_turno_en == datetime(2026, 12, 17, 6, 0, tzinfo=ZONA_HORARIA_COLOMBIA)


def _conductor(*turnos: TurnoHorario) -> ConductorBus:
    return ConductorBus(
        empresa_id="emp-1",
        cedula="1122334455",
        nombre="Luis Mora",
        horarios_turno=list(turnos),
        activo=True,
    )


def test_el_turno_se_compara_en_hora_de_colombia_aunque_el_servidor_use_utc() -> None:
    conductor = _conductor_con_turno_diurno()
    # 13:00 UTC son las 08:00 en Colombia: está dentro del turno de 06:00 a 14:00.
    a_las_8 = conductor.evaluar_inicio_ruta(datetime(2026, 12, 16, 13, 0, tzinfo=UTC), 60)
    # 07:00 UTC son las 02:00 en Colombia: todavía no empieza.
    a_las_2 = conductor.evaluar_inicio_ruta(datetime(2026, 12, 16, 7, 0, tzinfo=UTC), 60)

    assert a_las_8.permitido is True
    assert a_las_8.fin_turno_en == datetime(2026, 12, 16, 19, 0, tzinfo=UTC)
    assert a_las_2.codigo_error == "FUERA_MARGEN_ANTICIPACION"


def test_el_dia_de_la_semana_es_el_de_colombia_cuando_en_utc_ya_cambio() -> None:
    # Miércoles 16 a las 20:00 en Colombia ya es jueves 17 en UTC.
    momento = datetime(2026, 12, 17, 1, 0, tzinfo=UTC)
    miercoles = _conductor(TurnoHorario("14:00", "22:00", dia_semana=2))
    jueves = _conductor(TurnoHorario("14:00", "22:00", dia_semana=3))

    assert miercoles.evaluar_inicio_ruta(momento, 60).permitido is True
    assert jueves.evaluar_inicio_ruta(momento, 60).codigo_error == "FUERA_DE_TURNO"


def test_turno_que_cruza_medianoche_sigue_vigente_en_la_madrugada() -> None:
    # Turno del miércoles 22:00 al jueves 06:00.
    conductor = _conductor(TurnoHorario("22:00", "06:00", dia_semana=2))
    zona = ZONA_HORARIA_COLOMBIA
    jueves_2am = conductor.evaluar_inicio_ruta(datetime(2026, 12, 17, 2, 0, tzinfo=zona), 60)
    jueves_530 = conductor.evaluar_inicio_ruta(datetime(2026, 12, 17, 5, 30, tzinfo=zona), 60)
    miercoles_2am = conductor.evaluar_inicio_ruta(datetime(2026, 12, 16, 2, 0, tzinfo=zona), 60)

    assert jueves_2am.permitido is True
    assert jueves_2am.fin_turno_en == datetime(2026, 12, 17, 6, 0, tzinfo=zona)
    assert jueves_530.codigo_error == "TURNO_INSUFICIENTE_PARA_FINALIZAR"
    assert miercoles_2am.permitido is False


def test_margen_de_un_turno_que_empieza_a_medianoche_cuenta_desde_la_noche_anterior() -> None:
    conductor = _conductor(TurnoHorario("00:00", "08:00", dia_semana=3))
    resultado = conductor.evaluar_inicio_ruta(
        datetime(2026, 12, 16, 23, 52, tzinfo=ZONA_HORARIA_COLOMBIA), 60
    )

    assert resultado.permitido is True


def test_el_siguiente_turno_habilita_aunque_el_nocturno_este_por_terminar() -> None:
    conductor = _conductor(TurnoHorario("22:00", "06:00"), TurnoHorario("06:00", "14:00"))
    resultado = conductor.evaluar_inicio_ruta(
        datetime(2026, 12, 17, 5, 55, tzinfo=ZONA_HORARIA_COLOMBIA), 60
    )

    assert resultado.permitido is True
    assert resultado.fin_turno_en == datetime(2026, 12, 17, 14, 0, tzinfo=ZONA_HORARIA_COLOMBIA)


def test_turno_finalizado_informa_la_hora_de_fin() -> None:
    resultado = _conductor_con_turno_diurno().evaluar_inicio_ruta(
        datetime(2026, 12, 16, 15, 0, tzinfo=ZONA_HORARIA_COLOMBIA), 60
    )

    assert resultado.codigo_error == "TURNO_FINALIZADO"
    assert "14:00" in resultado.motivo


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
