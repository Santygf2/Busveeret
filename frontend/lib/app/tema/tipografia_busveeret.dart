import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Escala tipográfica de Busveeret.
///
/// Usa `Barlow` para lectura y señalética general (siempre en tipo oración) y
/// `Barlow Condensed` con cifras tabulares para códigos, cédulas, NIT, OTP y montos COP.
abstract final class TipografiaBusveeret {
  static TextTheme construirEsquema({required Color colorPrincipal, required Color colorSecundario}) {
    // `barlowTextTheme` trae los colores del tema claro: sin esto, los estilos que
    // no se redefinen abajo (`titleSmall`, `headlineSmall`...) salen casi negros
    // sobre el fondo oscuro.
    final base = GoogleFonts.barlowTextTheme().apply(
      bodyColor: colorPrincipal,
      displayColor: colorPrincipal,
    );
    return base.copyWith(
      displaySmall: GoogleFonts.barlow(
        fontSize: 30,
        height: 1.15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: colorPrincipal,
      ),
      headlineMedium: GoogleFonts.barlow(
        fontSize: 24,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: colorPrincipal,
      ),
      titleLarge: GoogleFonts.barlow(
        fontSize: 19,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: colorPrincipal,
      ),
      titleMedium: GoogleFonts.barlow(
        fontSize: 16,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: colorPrincipal,
      ),
      bodyLarge: GoogleFonts.barlow(
        fontSize: 16,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: colorPrincipal,
      ),
      bodyMedium: GoogleFonts.barlow(
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: colorSecundario,
      ),
      labelLarge: GoogleFonts.barlow(
        fontSize: 15,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: colorPrincipal,
      ),
      labelMedium: GoogleFonts.barlow(
        fontSize: 13,
        height: 1.25,
        fontWeight: FontWeight.w500,
        color: colorSecundario,
      ),
    );
  }

  /// Estilo condensado con cifras tabulares para montos COP, tiempos y métricas.
  static TextStyle cifraDestacada({
    required Color color,
    double tamano = 32,
  }) {
    return GoogleFonts.barlowCondensed(
      fontSize: tamano,
      height: 1.1,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.2,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Estilo tabular para cédulas, NIT, código de empresa y dígitos OTP.
  static TextStyle credencialTabular({
    required Color color,
    double tamano = 18,
  }) {
    return GoogleFonts.barlowCondensed(
      fontSize: tamano,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
