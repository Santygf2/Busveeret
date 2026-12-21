import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';

/// Etapa del pago de la suscripción, derivada del estado de la empresa.
enum EtapaPagoEmpresa { sinPagar, enProceso, rechazado, activa }

/// Recorrido Registro → Pago → Activa con el estado de cada etapa.
class ProgresoSuscripcion extends StatelessWidget {
  const ProgresoSuscripcion({super.key, required this.etapa});

  final EtapaPagoEmpresa etapa;

  @override
  Widget build(BuildContext context) {
    final activa = etapa == EtapaPagoEmpresa.activa;
    final pago = switch (etapa) {
      EtapaPagoEmpresa.sinPagar => _EstadoNodo.actual,
      EtapaPagoEmpresa.enProceso => _EstadoNodo.esperando,
      EtapaPagoEmpresa.rechazado => _EstadoNodo.fallido,
      EtapaPagoEmpresa.activa => _EstadoNodo.hecho,
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Nodo(etiqueta: 'Registro', estado: _EstadoNodo.hecho),
        const _Conector(completo: true),
        _Nodo(etiqueta: 'Pago', estado: pago),
        _Conector(completo: activa),
        _Nodo(
          etiqueta: 'Activa',
          estado: activa ? _EstadoNodo.hecho : _EstadoNodo.pendiente,
        ),
      ],
    );
  }
}

enum _EstadoNodo { hecho, actual, esperando, fallido, pendiente }

class _Nodo extends StatelessWidget {
  const _Nodo({required this.etiqueta, required this.estado});

  final String etiqueta;
  final _EstadoNodo estado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (color, icono) = switch (estado) {
      _EstadoNodo.hecho => (
        ColoresBusveeret.operacionVerde,
        Icons.check_rounded,
      ),
      _EstadoNodo.actual => (tema.colorScheme.primary, Icons.circle),
      _EstadoNodo.esperando => (
        ColoresBusveeret.turnoAmbar,
        Icons.hourglass_top_rounded,
      ),
      _EstadoNodo.fallido => (ColoresBusveeret.alertaRoja, Icons.close_rounded),
      _EstadoNodo.pendiente => (tema.colorScheme.outline, Icons.circle),
    };
    final esPunto = icono == Icons.circle;

    return SizedBox(
      width: 64,
      child: Column(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.14),
              border: Border.all(color: color, width: 1.5),
            ),
            child: Icon(icono, size: esPunto ? 8 : 15, color: color),
          ),
          const SizedBox(height: 6),
          Text(
            etiqueta,
            style: tema.textTheme.labelMedium?.copyWith(
              color: estado == _EstadoNodo.pendiente ? null : color,
            ),
          ),
        ],
      ),
    );
  }
}

class _Conector extends StatelessWidget {
  const _Conector({required this.completo});

  final bool completo;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          height: 2,
          color: completo
              ? ColoresBusveeret.operacionVerde.withValues(alpha: 0.6)
              : Theme.of(context).colorScheme.outline,
        ),
      ),
    );
  }
}
