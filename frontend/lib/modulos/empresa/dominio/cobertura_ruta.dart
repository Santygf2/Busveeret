import '../../flota_bus/modelos/modelos_flota_bus.dart';

/// Tramo del día en minutos desde la medianoche.
typedef TramoDia = ({int inicio, int fin});

/// Horas de hoy en que una ruta tiene al menos un conductor de turno.
///
/// Solo se consideran huecos los que quedan entre dos turnos: antes del
/// primero y después del último la ruta simplemente no presta servicio.
class CoberturaRuta {
  const CoberturaRuta._({required this.conductores, required this.tramos});

  static const int minutosDia = 1440;

  /// Conductores habilitados que tienen esta ruta asignada.
  final int conductores;

  /// Tramos cubiertos, ordenados y sin cruces.
  final List<TramoDia> tramos;

  List<TramoDia> get huecos => [
    for (var i = 1; i < tramos.length; i++)
      (inicio: tramos[i - 1].fin, fin: tramos[i].inicio),
  ];

  /// Hay conductores asignados, pero falta alguien en algún momento de hoy.
  bool get incompleta =>
      conductores > 0 && (tramos.isEmpty || huecos.isNotEmpty);

  static CoberturaRuta leer(
    RutaBus ruta,
    List<ConductorBus> conductores,
    DateTime ahora,
  ) {
    final hoy = ahora.weekday - 1; // 0 = lunes, igual que el backend.
    final ayer = (hoy + 6) % 7;
    final asignados = [
      for (final c in conductores)
        if (c.activo && c.rutaHabitualId == ruta.id) c,
    ];
    final sueltos = <TramoDia>[];
    for (final turno in asignados.expand((c) => c.horariosTurno)) {
      final inicio = _minutos(turno.horaInicio);
      final fin = _minutos(turno.horaFin);
      final cruzaMedianoche = fin <= inicio;
      final dia = turno.diaSemana;
      if (dia == null || dia == hoy) {
        sueltos.add((inicio: inicio, fin: cruzaMedianoche ? minutosDia : fin));
      }
      // La madrugada de hoy pertenece al turno que empezó anoche.
      if (cruzaMedianoche && fin > 0 && (dia == null || dia == ayer)) {
        sueltos.add((inicio: 0, fin: fin));
      }
    }
    sueltos.sort((a, b) => a.inicio.compareTo(b.inicio));

    final unidos = <TramoDia>[];
    for (final t in sueltos) {
      if (unidos.isNotEmpty && t.inicio <= unidos.last.fin) {
        final previo = unidos.removeLast();
        unidos.add((
          inicio: previo.inicio,
          fin: t.fin > previo.fin ? t.fin : previo.fin,
        ));
      } else {
        unidos.add(t);
      }
    }
    return CoberturaRuta._(conductores: asignados.length, tramos: unidos);
  }

  static int _minutos(String hhmm) {
    final partes = hhmm.split(':');
    final hora = int.tryParse(partes.first) ?? 0;
    final minuto = partes.length > 1 ? int.tryParse(partes[1]) ?? 0 : 0;
    return (hora * 60 + minuto).clamp(0, minutosDia);
  }

  static String hora(int minutos) =>
      '${(minutos ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutos % 60).toString().padLeft(2, '0')}';
}
