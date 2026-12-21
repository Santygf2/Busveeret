import 'package:material_ui/material_ui.dart';

import '../../../flota_bus/modelos/modelos_flota_bus.dart';

/// Utilidades para mostrar y validar los turnos de un conductor.
abstract final class TurnosConductor {
  /// `0` = lunes .. `6` = domingo, igual que el backend.
  static const List<String> dias = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];

  static const List<String> _diasCortos = [
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];

  /// Texto corto para una ficha: "05:00 – 22:00 · Lun" o sin día si aplica todos.
  static String etiqueta(TurnoHorario turno) {
    final dia = turno.diaSemana;
    final base = '${turno.horaInicio} – ${turno.horaFin}';
    return dia == null || dia < 0 || dia > 6
        ? base
        : '$base · ${_diasCortos[dia]}';
  }

  static TimeOfDay aHora(String hhmm) {
    final partes = hhmm.split(':');
    final hora = int.tryParse(partes.first) ?? 0;
    final minuto = partes.length > 1 ? int.tryParse(partes[1]) ?? 0 : 0;
    return TimeOfDay(hour: hora.clamp(0, 23), minute: minuto.clamp(0, 59));
  }

  static String aTexto(TimeOfDay hora) =>
      '${hora.hour.toString().padLeft(2, '0')}:'
      '${hora.minute.toString().padLeft(2, '0')}';

  /// Devuelve un error por turno (o `null` si está bien).
  ///
  /// Un turno cuyo fin es menor que su inicio cruza la medianoche.
  static List<String?> validar(List<TurnoHorario> turnos) {
    final errores = List<String?>.filled(turnos.length, null);
    for (var i = 0; i < turnos.length; i++) {
      final (inicio, fin) = _minutos(turnos[i]);
      if (inicio == fin % 1440) {
        errores[i] = 'El inicio y el fin no pueden ser la misma hora.';
        continue;
      }
      for (var j = 0; j < i; j++) {
        if (errores[j] != null) continue;
        if (_mismosDias(turnos[i], turnos[j]) &&
            _seCruzan(turnos[i], turnos[j])) {
          errores[i] = 'Se cruza con el turno ${j + 1}.';
          break;
        }
      }
    }
    return errores;
  }

  static (int, int) _minutos(TurnoHorario turno) {
    final inicio = aHora(turno.horaInicio);
    final fin = aHora(turno.horaFin);
    final mInicio = inicio.hour * 60 + inicio.minute;
    var mFin = fin.hour * 60 + fin.minute;
    if (mFin <= mInicio) mFin += 1440;
    return (mInicio, mFin);
  }

  static bool _mismosDias(TurnoHorario a, TurnoHorario b) =>
      a.diaSemana == null || b.diaSemana == null || a.diaSemana == b.diaSemana;

  static bool _seCruzan(TurnoHorario a, TurnoHorario b) {
    final (ai, af) = _minutos(a);
    final (bi, bf) = _minutos(b);
    for (final desfase in const [-1440, 0, 1440]) {
      if (ai < bf + desfase && bi + desfase < af) return true;
    }
    return false;
  }
}
