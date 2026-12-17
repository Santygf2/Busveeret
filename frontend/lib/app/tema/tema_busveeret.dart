import 'package:material_ui/material_ui.dart';

import 'colores_busveeret.dart';
import 'tipografia_busveeret.dart';

/// Temas oficiales de BusVeeret para Flutter basados en `BusTrackerTheme.kt`.
abstract final class TemaBusveeret {
  /// Tema claro complementario (`#FDF9F6`).
  static ThemeData get claro {
    final esquemaColor = const ColorScheme.light(
      primary: ColoresBusveeret.rutaCian,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFDDE9FF),
      onPrimaryContainer: ColoresBusveeret.tinta,
      secondary: Color(0xFFEADFFD),
      onSecondary: ColoresBusveeret.tinta,
      surface: ColoresBusveeret.superficieClara,
      onSurface: ColoresBusveeret.tinta,
      error: Color(0xFFB3261E),
      onError: Colors.white,
      outline: ColoresBusveeret.bordeClaro,
    );

    final tipografia = TipografiaBusveeret.construirEsquema(
      colorPrincipal: ColoresBusveeret.tinta,
      colorSecundario: ColoresBusveeret.tintaSecundaria,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: esquemaColor,
      scaffoldBackgroundColor: ColoresBusveeret.papelEstacion,
      textTheme: tipografia,
      dividerTheme: const DividerThemeData(
        color: ColoresBusveeret.bordeClaro,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: ColoresBusveeret.papelEstacion,
        foregroundColor: ColoresBusveeret.tinta,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: tipografia.titleLarge,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ColoresBusveeret.superficieClara,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: tipografia.bodyLarge?.copyWith(color: ColoresBusveeret.tintaSecundaria),
        errorStyle: tipografia.labelMedium?.copyWith(color: const Color(0xFFB3261E)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeClaro, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeClaro, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: ColoresBusveeret.rutaCian, width: 1.8),
        ),
      ),
    );
  }

  /// Tema oscuro oficial BusVeeret (`#0A0A0A` + `#1A1A1A` + `#00E5FF` Neón Cian).
  static ThemeData get cabinaOscura {
    final esquemaColor = const ColorScheme.dark(
      primary: ColoresBusveeret.rutaCianCabina,
      onPrimary: ColoresBusveeret.asfalto,
      primaryContainer: ColoresBusveeret.rutaCianFondo,
      onPrimaryContainer: ColoresBusveeret.rutaCianCabina,
      secondary: ColoresBusveeret.purpuraMarca,
      onSecondary: Colors.white,
      tertiary: ColoresBusveeret.operacionVerde,
      onTertiary: ColoresBusveeret.asfalto,
      surface: ColoresBusveeret.superficieCabina,
      onSurface: ColoresBusveeret.tintaClara,
      error: ColoresBusveeret.alertaRojaCabina,
      onError: ColoresBusveeret.asfalto,
      outline: ColoresBusveeret.bordeCabina,
    );

    final tipografia = TipografiaBusveeret.construirEsquema(
      colorPrincipal: ColoresBusveeret.tintaClara,
      colorSecundario: ColoresBusveeret.tintaClaraSecundaria,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: esquemaColor,
      scaffoldBackgroundColor: ColoresBusveeret.asfalto,
      textTheme: tipografia,
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.10),
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: ColoresBusveeret.asfalto,
        foregroundColor: ColoresBusveeret.tintaClara,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: tipografia.titleLarge,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ColoresBusveeret.superficieCabina,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ColoresBusveeret.superficieCabina,
        selectedColor: ColoresBusveeret.rutaCianFondo,
        side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        labelStyle: tipografia.labelMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ColoresBusveeret.superficieCabina,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: tipografia.bodyLarge?.copyWith(color: ColoresBusveeret.tintaClaraSecundaria),
        errorStyle: tipografia.labelMedium?.copyWith(color: ColoresBusveeret.alertaRojaCabina),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12), width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12), width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: ColoresBusveeret.rutaCianCabina, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: ColoresBusveeret.alertaRojaCabina, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: ColoresBusveeret.alertaRojaCabina, width: 1.8),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ColoresBusveeret.superficieCabina,
        contentTextStyle: tipografia.bodyMedium?.copyWith(color: ColoresBusveeret.tintaClara),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: ColoresBusveeret.rutaCianCabina, width: 0.8),
        ),
      ),
    );
  }
}
