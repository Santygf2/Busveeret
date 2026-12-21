import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';

/// Recuadro rojo de la cabina que muestra el último error de la operación.
class AvisoErrorCabina extends StatelessWidget {
  const AvisoErrorCabina({super.key, required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoresBusveeret.alertaRojaCabina.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColoresBusveeret.alertaRojaCabina),
      ),
      child: Text(
        mensaje,
        style: tema.textTheme.bodyMedium?.copyWith(
          color: ColoresBusveeret.tintaClara,
        ),
      ),
    );
  }
}
