import '../../autenticacion/modelos/modelos_autenticacion.dart';

/// Vigencia real de la suscripción de una empresa.
///
/// Al pasar la fecha el backend deja de admitir a los conductores, pero el
/// estado guardado sigue en "activa": hay que mirar también la fecha.
extension VigenciaSuscripcion on EmpresaResumen {
  bool vencida(DateTime ahora) =>
      estadoSuscripcion == EstadoSuscripcionEmpresa.vencida ||
      (estadoSuscripcion == EstadoSuscripcionEmpresa.activa &&
          (suscripcionVigenteHasta?.isBefore(ahora) ?? false));

  bool operativa(DateTime ahora) =>
      estadoSuscripcion == EstadoSuscripcionEmpresa.activa && !vencida(ahora);

  /// Días de calendario que quedan; `null` si no hay fecha de vencimiento.
  int? diasRestantes(DateTime ahora) {
    final vence = suscripcionVigenteHasta;
    if (vence == null) return null;
    if (vence.isBefore(ahora)) return 0;
    final v = vence.toLocal();
    final a = ahora.toLocal();
    return DateTime.utc(
      v.year,
      v.month,
      v.day,
    ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  }
}

/// Fechas y plazos en español para el módulo Empresa.
abstract final class FechasEmpresa {
  static const List<String> _meses = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  /// El backend envía UTC; se muestra el día que corresponde al celular.
  static String larga(DateTime fecha) {
    final f = fecha.toLocal();
    return '${f.day} de ${_meses[f.month - 1]} de ${f.year}';
  }

  static String enCuantosDias(int dias) => switch (dias) {
    0 => 'hoy',
    1 => 'mañana',
    _ => 'en $dias días',
  };
}
