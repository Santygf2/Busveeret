import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';

/// Recuadro cian para avisos que no son errores (por ejemplo, ruta recuperada).
class AvisoInformativoCabina extends StatelessWidget {
  const AvisoInformativoCabina({super.key, required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ColoresBusveeret.rutaCianCabina.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ColoresBusveeret.rutaCianCabina),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              color: ColoresBusveeret.rutaCianCabina,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: ColoresBusveeret.tintaClara,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
