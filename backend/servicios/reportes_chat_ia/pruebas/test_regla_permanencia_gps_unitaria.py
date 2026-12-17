"""Pruebas unitarias de la regla espacio-temporal 5 minutos / 30 metros (Módulo 04)."""

from datetime import datetime, timedelta, timezone

from servicios.reportes_chat_ia.dominio.entidades import (
    PuntoGPS,
    evaluar_ventana_permanencia_gps,
)


def test_regla_5_min_30_m_caso_positivo_detenido() -> None:
    """Bus completamente detenido durante 5 minutos exactos cumple la regla."""
    t0 = datetime(2026, 12, 16, 14, 0, 0, tzinfo=timezone.utc)
    puntos = [
        PuntoGPS(latitud=6.244200, longitud=-75.581200, registrado_en=t0 + timedelta(seconds=s))
        for s in range(0, 301, 60)
    ]

    resultado = evaluar_ventana_permanencia_gps(puntos)
    assert resultado.cumple_permanencia is True
    assert resultado.desplazamiento_excedido is False
    assert resultado.permanencia_segundos >= 300.0
    assert resultado.distancia_maxima_metros == 0.0


def test_regla_5_min_30_m_absorbe_deriva_gps_menor_a_30_m() -> None:
    """Oscilaciones urbanas de deriva GPS (~10-18 m) durante 5 min siguen activando el reporte."""
    t0 = datetime(2026, 12, 16, 14, 0, 0, tzinfo=timezone.utc)
    ancla = PuntoGPS(latitud=6.244200, longitud=-75.581200, registrado_en=t0)
    # 0.0001 grados de latitud ≈ 11.1 metros
    desplazamientos = [
        (0.0, 0.0),
        (0.00010, 0.00005),   # ~12.4 m
        (-0.00012, 0.00008),  # ~16.0 m
        (0.00008, -0.00010),  # ~14.2 m
        (-0.00005, -0.00007), # ~9.5 m
        (0.00011, 0.00006),   # ~13.9 m
    ]
    puntos = [
        PuntoGPS(
            latitud=ancla.latitud + dlat,
            longitud=ancla.longitud + dlon,
            registrado_en=t0 + timedelta(seconds=idx * 60),
        )
        for idx, (dlat, dlon) in enumerate(desplazamientos)
    ]

    resultado = evaluar_ventana_permanencia_gps(puntos, punto_anclaje=ancla)
    assert resultado.cumple_permanencia is True
    assert resultado.desplazamiento_excedido is False
    assert resultado.distancia_maxima_metros <= 30.0
    assert resultado.permanencia_segundos >= 300.0


def test_regla_5_min_30_m_caso_negativo_por_movimiento_mayor_a_30_m() -> None:
    """Si el bus se desplaza > 30 m antes de cumplir 5 min, marca desplazamiento excedido."""
    t0 = datetime(2026, 12, 16, 14, 0, 0, tzinfo=timezone.utc)
    ancla = PuntoGPS(latitud=6.244200, longitud=-75.581200, registrado_en=t0)
    puntos = [
        ancla,
        PuntoGPS(latitud=6.244250, longitud=-75.581200, registrado_en=t0 + timedelta(seconds=60)),
        # ~55.6 metros al norte (> 30 m)
        PuntoGPS(latitud=6.244700, longitud=-75.581200, registrado_en=t0 + timedelta(seconds=120)),
    ]

    resultado = evaluar_ventana_permanencia_gps(puntos, punto_anclaje=ancla)
    assert resultado.cumple_permanencia is False
    assert resultado.desplazamiento_excedido is True
    assert resultado.distancia_maxima_metros > 30.0


def test_regla_5_min_30_m_permanencia_parcial_sigue_pendiente() -> None:
    """Con menos de 5 min detenido y sin superar 30 m, no activa ni descarta todavía."""
    t0 = datetime(2026, 12, 16, 14, 0, 0, tzinfo=timezone.utc)
    ancla = PuntoGPS(latitud=6.244200, longitud=-75.581200, registrado_en=t0)
    puntos = [
        ancla,
        PuntoGPS(latitud=6.244230, longitud=-75.581210, registrado_en=t0 + timedelta(seconds=120)),
    ]

    resultado = evaluar_ventana_permanencia_gps(puntos, punto_anclaje=ancla)
    assert resultado.cumple_permanencia is False
    assert resultado.desplazamiento_excedido is False
    assert resultado.permanencia_segundos == 120.0
