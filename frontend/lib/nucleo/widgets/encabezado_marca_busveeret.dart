import 'package:material_ui/material_ui.dart';

import '../../app/tema/colores_busveeret.dart';

/// Encabezado oficial de marca BusVeeret con el logo real de la aplicación
/// enmarcado en su halo cian neón (`#00E5FF`).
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
          width: 34,
          height: 34,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ColoresBusveeret.superficieCabina,
            border: Border.all(
              color: acento.withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/imagenes/busveeret_logo.png',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Icon(
                Icons.directions_bus_rounded,
                size: 18,
                color: acento,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'BusVeeret',
          style: tema.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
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
