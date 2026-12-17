import 'package:material_ui/material_ui.dart';

import '../../app/tema/colores_busveeret.dart';

/// Tono operativo de una insignia de estado.
enum TonoInsigniaEstado {
  activo,
  pendiente,
  alerta,
  informativo,
}

/// Insignia compacta con punto indicador y texto en tipo oración.
class InsigniaEstado extends StatelessWidget {
  const InsigniaEstado({
    super.key,
    required this.texto,
    required this.tono,
  });

  final String texto;
  final TonoInsigniaEstado tono;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esOscuro = tema.brightness == Brightness.dark;

    final Color colorTexto;
    final Color colorFondo;

    switch (tono) {
      case TonoInsigniaEstado.activo:
        colorTexto = esOscuro ? const Color(0xFF4ADE80) : ColoresBusveeret.operacionVerde;
        colorFondo = esOscuro
            ? ColoresBusveeret.operacionVerde.withValues(alpha: 0.22)
            : ColoresBusveeret.operacionVerdeFondo;
      case TonoInsigniaEstado.pendiente:
        colorTexto = esOscuro ? ColoresBusveeret.turnoAmbarCabina : ColoresBusveeret.turnoAmbar;
        colorFondo = esOscuro
            ? ColoresBusveeret.turnoAmbarCabina.withValues(alpha: 0.2)
            : ColoresBusveeret.turnoAmbarFondo;
      case TonoInsigniaEstado.alerta:
        colorTexto = esOscuro ? ColoresBusveeret.alertaRojaCabina : ColoresBusveeret.alertaRoja;
        colorFondo = esOscuro
            ? ColoresBusveeret.alertaRojaCabina.withValues(alpha: 0.2)
            : ColoresBusveeret.alertaRojaFondo;
      case TonoInsigniaEstado.informativo:
        colorTexto = esOscuro ? ColoresBusveeret.rutaCianCabina : ColoresBusveeret.rutaCian;
        colorFondo = esOscuro
            ? ColoresBusveeret.rutaCianCabina.withValues(alpha: 0.16)
            : ColoresBusveeret.rutaCianFondo;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colorFondo,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: colorTexto,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.labelMedium?.copyWith(
                color: colorTexto,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
