import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';

/// Resumen del plan mensual presentado como un recibo.
class ReciboPlanWompi extends StatelessWidget {
  const ReciboPlanWompi({super.key, required this.montoCop});

  final int montoCop;

  static const List<String> _incluye = [
    'Panel de flota con buses en el mapa',
    'Código único para tus conductores',
    'Rutas, turnos y desvíos temporales',
  ];

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Plan mensual de flota', style: tema.textTheme.titleMedium),
          const SizedBox(height: 12),
          for (final linea in _incluye) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.check_rounded,
                    size: 17,
                    color: tema.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(linea, style: tema.textTheme.bodyMedium)),
              ],
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 6),
          const _LineaPunteada(),
          const SizedBox(height: 12),
          // El monto nunca se corta: si no cabe al lado de la etiqueta baja a
          // su propia línea, y en pantallas mínimas se reduce un poco.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            runSpacing: 2,
            children: [
              Text('Total cada mes', style: tema.textTheme.bodyLarge),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  ValidadoresFormulario.formatearCop(montoCop),
                  maxLines: 1,
                  style: TipografiaBusveeret.cifraDestacada(
                    color: tema.colorScheme.onSurface,
                    tamano: 30,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Pagas en pesos colombianos a través de Wompi.',
            style: tema.textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}

class _LineaPunteada extends StatelessWidget {
  const _LineaPunteada();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _PintorLineaPunteada()),
    );
  }
}

class _PintorLineaPunteada extends CustomPainter {
  const _PintorLineaPunteada();

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = ColoresBusveeret.bordeCabina
      ..strokeWidth = 1;
    const trazo = 5.0;
    const hueco = 4.0;
    for (var x = 0.0; x < size.width; x += trazo + hueco) {
      canvas.drawLine(Offset(x, 0), Offset(x + trazo, 0), pincel);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
