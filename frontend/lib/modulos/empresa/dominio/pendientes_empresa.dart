import '../../autenticacion/modelos/modelos_autenticacion.dart';
import '../../flota_bus/modelos/modelos_flota_bus.dart';
import 'alertas_flota.dart';
import 'cobertura_ruta.dart';
import 'vigencia_suscripcion.dart';

/// Adónde lleva un pendiente al tocarlo.
enum DestinoPendiente {
  suscripcion,
  busesPorAtender,
  conductoresSinRuta,
  conductoresSinTurnos,
  rutasSinConductor,
  rutasConHuecos,
  rutasConDesvio,
}

/// Algo que el administrador debería revisar hoy.
typedef PendienteEmpresa = ({
  String texto,
  String motivo,
  DestinoPendiente destino,
});

/// Reúne en una sola lista lo que está incompleto o requiere atención,
/// empezando por lo que más afecta la operación.
abstract final class PendientesEmpresa {
  static const int diasAvisoVencimiento = 7;

  static List<PendienteEmpresa> reunir({
    required List<ConductorBus> conductores,
    required List<RutaBus> rutas,
    required Map<String, Set<AlertaBus>> alertas,
    required DateTime ahora,
    EmpresaResumen? empresa,
  }) {
    int buses(AlertaBus tipo) =>
        alertas.values.where((a) => a.contains(tipo)).length;

    final idsRutas = {for (final r in rutas) r.id};
    final activos = conductores.where((c) => c.activo).toList();
    final sinRuta = [
      for (final c in activos)
        if (!idsRutas.contains(c.rutaHabitualId)) c.nombre,
    ];
    final sinTurnos = [
      for (final c in activos)
        if (c.horariosTurno.isEmpty) c.nombre,
    ];
    final coberturas = {
      for (final r in rutas) r: CoberturaRuta.leer(r, conductores, ahora),
    };
    final sinConductor = [
      for (final e in coberturas.entries)
        if (e.value.conductores == 0) e.key.nombre,
    ];
    final conHuecos = [
      for (final e in coberturas.entries)
        if (e.value.incompleta) e.key.nombre,
    ];
    final conDesvio = [
      for (final r in rutas)
        if (r.tieneDesvioActivo) r.nombre,
    ];

    return [
      ?_vencimiento(empresa, ahora),
      for (final (tipo, uno, varios, motivo) in const [
        (
          AlertaBus.fueraDeRuta,
          '1 bus se alejó de su recorrido',
          'buses se alejaron de su recorrido',
          'Llama al conductor o publica un desvío.',
        ),
        (
          AlertaBus.sinSenal,
          '1 bus sin señal',
          'buses sin señal',
          'Los pasajeros no ven dónde va.',
        ),
        (
          AlertaBus.pegado,
          '1 bus va pegado a otro',
          'buses van pegados',
          'Dos buses juntos prestan el servicio de uno.',
        ),
        (
          AlertaBus.turnoVencido,
          '1 bus sigue en ruta con el turno vencido',
          'buses siguen en ruta con el turno vencido',
          'El conductor debe terminar el recorrido.',
        ),
      ])
        if (buses(tipo) case final n when n > 0)
          (
            texto: n == 1 ? uno : '$n $varios',
            motivo: motivo,
            destino: DestinoPendiente.busesPorAtender,
          ),
      if (sinRuta.isNotEmpty)
        (
          texto: sinRuta.length == 1
              ? '${sinRuta.single} no tiene ruta'
              : '${sinRuta.length} conductores sin ruta',
          motivo: 'Asígnala para saber qué ruta cubre.',
          destino: DestinoPendiente.conductoresSinRuta,
        ),
      if (sinTurnos.isNotEmpty)
        (
          texto: sinTurnos.length == 1
              ? '${sinTurnos.single} no tiene turnos'
              : '${sinTurnos.length} conductores sin turnos',
          motivo: 'Sin turno no puede iniciar una ruta.',
          destino: DestinoPendiente.conductoresSinTurnos,
        ),
      if (sinConductor.isNotEmpty)
        (
          texto: sinConductor.length == 1
              ? '${sinConductor.single} no tiene conductor'
              : '${sinConductor.length} rutas sin conductor',
          motivo: 'Nadie la está cubriendo.',
          destino: DestinoPendiente.rutasSinConductor,
        ),
      if (conHuecos.isNotEmpty)
        (
          texto: conHuecos.length == 1
              ? '${conHuecos.single} tiene horas sin cubrir hoy'
              : '${conHuecos.length} rutas con horas sin cubrir hoy',
          motivo: 'Ajusta los turnos de sus conductores.',
          destino: DestinoPendiente.rutasConHuecos,
        ),
      if (conDesvio.isNotEmpty)
        (
          texto: conDesvio.length == 1
              ? '${conDesvio.single} sigue con desvío'
              : '${conDesvio.length} rutas siguen con desvío',
          motivo: 'Restaura la ruta cuando abran la vía.',
          destino: DestinoPendiente.rutasConDesvio,
        ),
    ];
  }

  static PendienteEmpresa? _vencimiento(
    EmpresaResumen? empresa,
    DateTime ahora,
  ) {
    if (empresa == null) return null;
    if (empresa.vencida(ahora)) {
      return (
        texto: 'Tu suscripción venció',
        motivo: 'Renueva para que tus conductores puedan entrar.',
        destino: DestinoPendiente.suscripcion,
      );
    }
    final dias = empresa.diasRestantes(ahora);
    if (dias == null || dias > diasAvisoVencimiento) return null;
    return (
      texto: 'Tu suscripción vence ${FechasEmpresa.enCuantosDias(dias)}',
      motivo: 'Renueva a tiempo: los días que te quedan se conservan.',
      destino: DestinoPendiente.suscripcion,
    );
  }
}
