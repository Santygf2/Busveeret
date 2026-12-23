import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';

/// Tipos de botón de la cabina.
enum TipoBotonCabina { principal, secundario, peligro }

/// Botón grande de la cabina: fácil de tocar en el bus y crece si el conductor
/// usa letra grande en su celular (el texto pasa a otra línea, no se corta).
class BotonOperacionCabina extends StatelessWidget {
  const BotonOperacionCabina({
    super.key,
    required this.etiqueta,
    required this.alPresionar,
    this.tipo = TipoBotonCabina.secundario,
    this.icono,
    this.cargando = false,
  });

  static const double alturaMinima = 60;

  final String etiqueta;

  /// `null` deshabilita el botón.
  final VoidCallback? alPresionar;
  final TipoBotonCabina tipo;
  final IconData? icono;
  final bool cargando;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (fondo, contenido, borde) = switch (tipo) {
      TipoBotonCabina.principal => (
        tema.colorScheme.primary,
        tema.colorScheme.onPrimary,
        BorderSide.none,
      ),
      TipoBotonCabina.secundario => (
        ColoresBusveeret.superficieVariante,
        ColoresBusveeret.tintaClara,
        const BorderSide(color: ColoresBusveeret.bordeCabina),
      ),
      TipoBotonCabina.peligro => (
        const Color(0xFF9E3B46),
        const Color(0xFFF8FAFC),
        BorderSide.none,
      ),
    };

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: cargando ? null : alPresionar,
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(0, alturaMinima),
          backgroundColor: fondo,
          foregroundColor: contenido,
          disabledBackgroundColor: fondo.withValues(alpha: 0.40),
          disabledForegroundColor: contenido.withValues(alpha: 0.65),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: borde,
          ),
        ),
        child: cargando
            ? SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: contenido,
                  semanticsLabel: '$etiqueta, en proceso',
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icono != null) ...[
                    Icon(icono, size: 22),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: Text(
                      etiqueta,
                      textAlign: TextAlign.center,
                      style: tema.textTheme.labelLarge?.copyWith(
                        color: alPresionar == null
                            ? contenido.withValues(alpha: 0.65)
                            : contenido,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
