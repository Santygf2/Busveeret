import 'package:material_ui/material_ui.dart';

import 'colores_busveeret.dart';
import 'tipografia_busveeret.dart';

/// Temas oficiales de Busveeret para Flutter.
abstract final class TemaBusveeret {
  /// Tema diurno ("papel de estación"): prioridad para formularios, Wompi y SuperAdmin.
  static ThemeData get claro {
    final esquemaColor = const ColorScheme.light(
      primary: ColoresBusveeret.rutaCian,
      onPrimary: Colors.white,
      primaryContainer: ColoresBusveeret.rutaCianFondo,
      onPrimaryContainer: ColoresBusveeret.tinta,
      secondary: ColoresBusveeret.tinta,
      onSecondary: Colors.white,
      surface: ColoresBusveeret.superficieClara,
      onSurface: ColoresBusveeret.tinta,
      error: ColoresBusveeret.alertaRoja,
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        hintStyle: tipografia.bodyLarge?.copyWith(color: ColoresBusveeret.tintaSecundaria),
        errorStyle: tipografia.labelMedium?.copyWith(color: ColoresBusveeret.alertaRoja),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeClaro, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeClaro, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.rutaCian, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.alertaRoja, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.alertaRoja, width: 1.8),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ColoresBusveeret.asfalto,
        contentTextStyle: tipografia.bodyMedium?.copyWith(color: ColoresBusveeret.tintaClara),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  /// Tema de cabina oscura ("asfalto"): usado en operación de Conductor de Bus y capa de mapa.
  static ThemeData get cabinaOscura {
    final esquemaColor = const ColorScheme.dark(
      primary: ColoresBusveeret.rutaCianCabina,
      onPrimary: ColoresBusveeret.asfalto,
      primaryContainer: ColoresBusveeret.superficieCabina,
      onPrimaryContainer: ColoresBusveeret.tintaClara,
      secondary: ColoresBusveeret.turnoAmbarCabina,
      onSecondary: ColoresBusveeret.asfalto,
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
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ColoresBusveeret.superficieCabina,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        hintStyle: tipografia.bodyLarge?.copyWith(color: ColoresBusveeret.tintaClaraSecundaria),
        errorStyle: tipografia.labelMedium?.copyWith(color: ColoresBusveeret.alertaRojaCabina),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeCabina, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.bordeCabina, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.rutaCianCabina, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.alertaRojaCabina, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ColoresBusveeret.alertaRojaCabina, width: 1.8),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ColoresBusveeret.superficieCabina,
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
