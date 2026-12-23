import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';

/// Recuadro rojo de la cabina que muestra el último error de la operación.
class AvisoErrorCabina extends StatelessWidget {
  const AvisoErrorCabina({super.key, required this.mensaje, this.alReintentar});

  final String mensaje;

  /// Si se indica, muestra el botón "Volver a cargar" bajo el mensaje.
  final VoidCallback? alReintentar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ColoresBusveeret.alertaRojaCabina.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ColoresBusveeret.alertaRojaCabina),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mensaje,
              style: tema.textTheme.bodyMedium?.copyWith(
                color: ColoresBusveeret.tintaClara,
              ),
            ),
            if (alReintentar != null) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: alReintentar,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Volver a cargar'),
                style: TextButton.styleFrom(
                  foregroundColor: ColoresBusveeret.tintaClara,
                  padding: EdgeInsets.zero,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
