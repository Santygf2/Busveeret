import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';

enum TonoAvisoEmpresa { error, informativo }

/// Aviso en línea para errores o información del módulo Empresa.
class AvisoEmpresa extends StatelessWidget {
  const AvisoEmpresa({
    super.key,
    required this.texto,
    this.tono = TonoAvisoEmpresa.error,
  });

  final String texto;
  final TonoAvisoEmpresa tono;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (fondo, acento, icono) = switch (tono) {
      TonoAvisoEmpresa.error => (
        ColoresBusveeret.alertaRojaFondo,
        ColoresBusveeret.alertaRoja,
        Icons.error_outline_rounded,
      ),
      TonoAvisoEmpresa.informativo => (
        ColoresBusveeret.rutaCianFondo,
        ColoresBusveeret.rutaCian,
        Icons.info_outline_rounded,
      ),
    };

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: acento.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icono, size: 19, color: acento),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                texto,
                style: tema.textTheme.bodyMedium?.copyWith(color: acento),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
