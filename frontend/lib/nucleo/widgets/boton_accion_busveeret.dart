import 'package:material_ui/material_ui.dart';

import '../../app/tema/colores_busveeret.dart';

/// Variantes funcionales de acción en Busveeret.
enum VarianteBotonBusveeret {
  primario,
  secundario,
  peligro,
}

/// Botón de acción en voz activa con altura cómoda y estado de carga inline.
class BotonAccionBusveeret extends StatelessWidget {
  const BotonAccionBusveeret({
    super.key,
    required this.etiqueta,
    required this.alPresionar,
    this.variante = VarianteBotonBusveeret.primario,
    this.cargando = false,
    this.icono,
    this.expandirAncho = true,
  });

  final String etiqueta;
  final VoidCallback? alPresionar;
  final VarianteBotonBusveeret variante;
  final bool cargando;
  final IconData? icono;
  final bool expandirAncho;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esOscuro = tema.brightness == Brightness.dark;
    final habilitado = alPresionar != null && !cargando;

    final Color colorFondo;
    final Color colorContenido;
    final BorderSide borde;

    switch (variante) {
      case VarianteBotonBusveeret.primario:
        colorFondo = tema.colorScheme.primary;
        colorContenido = tema.colorScheme.onPrimary;
        borde = BorderSide.none;
      case VarianteBotonBusveeret.secundario:
        colorFondo = esOscuro
            ? ColoresBusveeret.superficieVariante.withValues(alpha: 0.75)
            : ColoresBusveeret.superficieClara;
        colorContenido = tema.colorScheme.onSurface;
        borde = BorderSide(
          color: tema.colorScheme.outline.withValues(alpha: 0.85),
          width: 1,
        );
      case VarianteBotonBusveeret.peligro:
        colorFondo = esOscuro
            ? const Color(0xFF9E3B46)
            : const Color(0xFFC0392B);
        colorContenido = const Color(0xFFF8FAFC);
        borde = BorderSide.none;
    }

    // Desactivado o cargando, el fondo se apaga: el contenido usa el color de
    // texto general para seguir siendo legible.
    final colorApagado = tema.colorScheme.onSurface.withValues(alpha: 0.75);

    final boton = SizedBox(
      height: 48,
      width: expandirAncho ? double.infinity : null,
      child: ElevatedButton(
        onPressed: habilitado ? alPresionar : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: colorFondo,
          foregroundColor: colorContenido,
          disabledBackgroundColor: colorFondo.withValues(alpha: 0.40),
          disabledForegroundColor: colorApagado,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: borde,
          ),
        ),
        child: cargando
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: colorApagado,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icono != null) ...[
                    Icon(icono, size: 19),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      etiqueta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.labelLarge?.copyWith(
                        color: habilitado ? colorContenido : colorApagado,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );

    return boton;
  }
}
