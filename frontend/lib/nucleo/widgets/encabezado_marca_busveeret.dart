import 'package:material_ui/material_ui.dart';

/// Marca compacta inspirada en señalética de ruta: trazo cian + nombre Busveeret.
class EncabezadoMarcaBusveeret extends StatelessWidget {
  const EncabezadoMarcaBusveeret({
    super.key,
    this.accionDerecha,
  });

  final Widget? accionDerecha;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final acento = tema.colorScheme.primary;

    return Row(
      children: [
        Container(
          width: 24,
          height: 5,
          decoration: BoxDecoration(
            color: acento,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'Busveeret',
          style: tema.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(width: 8),
        if (accionDerecha != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: accionDerecha!,
            ),
          ),
        ],
      ],
    );
  }
}
