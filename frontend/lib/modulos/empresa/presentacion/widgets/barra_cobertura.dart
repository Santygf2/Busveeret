import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../dominio/cobertura_ruta.dart';

/// Las 24 horas de hoy en una línea: en verde, con conductor de turno; en
/// ámbar, las horas entre turnos en que la ruta se queda sin nadie.
class BarraCobertura extends StatelessWidget {
  const BarraCobertura({
    super.key,
    required this.cobertura,
    required this.ahora,
  });

  final CoberturaRuta cobertura;
  final DateTime ahora;

  String get _resumen {
    final tramos = cobertura.tramos;
    if (tramos.isEmpty) return 'Hoy nadie tiene turno en esta ruta';
    String rango(TramoDia t) =>
        '${CoberturaRuta.hora(t.inicio)} a ${CoberturaRuta.hora(t.fin)}';
    final huecos = cobertura.huecos;
    if (huecos.isNotEmpty) {
      final otros = huecos.length - 1;
      return 'Sin conductor de ${rango(huecos.first)}'
          '${otros == 0 ? '' : ' y $otros más'}';
    }
    return 'Cubierta hoy de ${rango(tramos.first)}';
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final suave = tema.textTheme.bodyMedium?.color;
    return Semantics(
      label: 'Turnos de hoy. $_resumen.',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _resumen,
            style: tema.textTheme.bodyMedium?.copyWith(
              color: cobertura.incompleta ? ColoresBusveeret.turnoAmbar : null,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 14,
            child: CustomPaint(
              painter: _PintorCobertura(
                cobertura: cobertura,
                minutoActual: ahora.hour * 60 + ahora.minute,
                fondo: tema.colorScheme.outline,
                marca: tema.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 4),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final h in const ['00', '06', '12', '18', '24'])
                  Text(
                    h,
                    style: tema.textTheme.labelSmall?.copyWith(color: suave),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PintorCobertura extends CustomPainter {
  _PintorCobertura({
    required this.cobertura,
    required this.minutoActual,
    required this.fondo,
    required this.marca,
  });

  final CoberturaRuta cobertura;
  final int minutoActual;
  final Color fondo;
  final Color marca;

  @override
  void paint(Canvas canvas, Size size) {
    const alto = 6.0;
    final arriba = (size.height - alto) / 2;
    void tramo(int inicio, int fin, Color color) => canvas.drawRRect(
      RRect.fromLTRBR(
        size.width * inicio / CoberturaRuta.minutosDia,
        arriba,
        size.width * fin / CoberturaRuta.minutosDia,
        arriba + alto,
        const Radius.circular(3),
      ),
      Paint()..color = color,
    );

    tramo(0, CoberturaRuta.minutosDia, fondo);
    for (final h in cobertura.huecos) {
      tramo(h.inicio, h.fin, ColoresBusveeret.turnoAmbar);
    }
    for (final t in cobertura.tramos) {
      tramo(t.inicio, t.fin, ColoresBusveeret.operacionVerde);
    }
    final x = (size.width * minutoActual / CoberturaRuta.minutosDia).clamp(
      1.0,
      size.width - 1,
    );
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = marca
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_PintorCobertura anterior) =>
      anterior.minutoActual != minutoActual ||
      anterior.cobertura != cobertura ||
      anterior.fondo != fondo;
}
