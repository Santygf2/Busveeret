import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';

/// Selector de ruta asignada con validación visual del turno y botón "Iniciar ruta".
class SelectorRutaConductor extends StatelessWidget {
  const SelectorRutaConductor({
    super.key,
    required this.rutas,
    required this.rutaSeleccionadaId,
    required this.validacion,
    required this.procesando,
    required this.alSeleccionarRuta,
    required this.alIniciarRuta,
  });

  final List<RutaBus> rutas;
  final String? rutaSeleccionadaId;
  final ResultadoValidacionTurno? validacion;
  final bool procesando;
  final ValueChanged<String> alSeleccionarRuta;

  /// `null` deshabilita el botón (sin ruta o turno no permitido).
  final VoidCallback? alIniciarRuta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Selecciona tu ruta asignada', style: tema.textTheme.titleMedium),
        const SizedBox(height: 10),
        for (final opcion in rutas)
          _OpcionRuta(
            ruta: opcion,
            seleccionada: opcion.id == rutaSeleccionadaId,
            alPresionar: () => alSeleccionarRuta(opcion.id),
          ),
        if (validacion != null) ...[
          const SizedBox(height: 8),
          TarjetaValidacionTurno(validacion: validacion!),
        ],
        const SizedBox(height: 20),
        BotonAccionBusveeret(
          etiqueta: 'Iniciar ruta',
          icono: Icons.play_arrow_rounded,
          cargando: procesando,
          alPresionar: alIniciarRuta,
        ),
      ],
    );
  }
}

class _OpcionRuta extends StatelessWidget {
  const _OpcionRuta({
    required this.ruta,
    required this.seleccionada,
    required this.alPresionar,
  });

  final RutaBus ruta;
  final bool seleccionada;
  final VoidCallback alPresionar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return GestureDetector(
      onTap: alPresionar,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ColoresBusveeret.superficieCabina,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: seleccionada
                ? ColoresBusveeret.rutaCianCabina
                : ColoresBusveeret.bordeCabina,
            width: seleccionada ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ruta.nombre, style: tema.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '${ruta.origen} a ${ruta.destino} · ${ruta.duracionEstimadaMin} min estimados',
              style: tema.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta verde/ámbar que indica si el turno permite iniciar la ruta elegida.
class TarjetaValidacionTurno extends StatelessWidget {
  const TarjetaValidacionTurno({super.key, required this.validacion});

  final ResultadoValidacionTurno validacion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ColoresBusveeret.superficieCabina,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: validacion.permitido
              ? ColoresBusveeret.operacionVerde
              : ColoresBusveeret.turnoAmbarCabina,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InsigniaEstado(
            texto: validacion.permitido
                ? 'Horario autorizado'
                : 'Inicio bloqueado por horario',
            tono: validacion.permitido
                ? TonoInsigniaEstado.activo
                : TonoInsigniaEstado.pendiente,
          ),
          const SizedBox(height: 8),
          Text(validacion.mensaje, style: tema.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
