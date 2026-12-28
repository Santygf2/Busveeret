import 'package:material_ui/material_ui.dart';

import 'colores_busveeret.dart';
import 'tipografia_busveeret.dart';

/// Temas oficiales de BusVeeret calibrados para lectura prolongada y descanso visual.
abstract final class TemaBusveeret {
  /// Tema claro complementario (`#FDF9F6`).
  static ThemeData get claro {
    final esquemaColor = const ColorScheme.light(
      primary: ColoresBusveeret.rutaCianClaro,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE2F4F8),
      onPrimaryContainer: ColoresBusveeret.tinta,
      secondary: ColoresBusveeret.purpuraMarca,
      onSecondary: Colors.white,
      surface: ColoresBusveeret.superficieClara,
      onSurface: ColoresBusveeret.tinta,
      error: Color(0xFFC0392B),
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        hintStyle: tipografia.bodyMedium?.copyWith(color: ColoresBusveeret.tintaSecundaria),
        errorStyle: tipografia.labelMedium?.copyWith(color: const Color(0xFFC0392B)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeClaro, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeClaro, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ColoresBusveeret.rutaCianClaro, width: 1.5),
        ),
      ),
    );
  }

  /// Tema oscuro sereno de BusVeeret (`#0F141A` + `#161D26` + `#18A8C2`).
  static ThemeData get cabinaOscura {
    final esquemaColor = const ColorScheme.dark(
      primary: ColoresBusveeret.rutaCian,
      // Texto oscuro sobre cian: 6,5:1. En blanco daba 2,7:1.
      onPrimary: ColoresBusveeret.asfalto,
      primaryContainer: ColoresBusveeret.rutaCianFondo,
      onPrimaryContainer: ColoresBusveeret.tintaClara,
      secondary: ColoresBusveeret.purpuraMarca,
      onSecondary: Color(0xFFF8FAFC),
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
      dividerTheme: const DividerThemeData(
        color: ColoresBusveeret.bordeCabina,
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
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: ColoresBusveeret.bordeCabina),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ColoresBusveeret.superficieCabina,
        selectedColor: ColoresBusveeret.rutaCianFondo,
        side: const BorderSide(color: ColoresBusveeret.bordeCabina),
        labelStyle: tipografia.labelMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF11171F),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        hintStyle: tipografia.bodyMedium?.copyWith(
          color: ColoresBusveeret.tintaClaraSecundaria.withValues(alpha: 0.85),
        ),
        errorStyle: tipografia.labelMedium?.copyWith(
          color: ColoresBusveeret.alertaRojaCabina,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeCabina, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeCabina, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ColoresBusveeret.rutaCianCabina, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ColoresBusveeret.alertaRojaCabina, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ColoresBusveeret.alertaRojaCabina, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ColoresBusveeret.superficieVariante,
        contentTextStyle: tipografia.bodyMedium?.copyWith(color: ColoresBusveeret.tintaClara),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: ColoresBusveeret.bordeCabina),
        ),
      ),
    );
  }
}
