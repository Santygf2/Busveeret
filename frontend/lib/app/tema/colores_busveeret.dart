import 'package:material_ui/material_ui.dart';

/// Paleta oficial de BusVeeret extraída de `BusTrackerTheme.kt` y `LoginScreen.kt`
/// (`aplicaciones/BusVeeret` y `BusVeeret-iOS`).
abstract final class ColoresBusveeret {
  // Superficies principales (Tema oscuro oficial BusVeeret)
  static const Color asfalto = Color(0xFF0A0A0A);
  static const Color asfaltoDegradado = Color(0xFF121212);
  static const Color superficieCabina = Color(0xFF1A1A1A);
  static const Color superficieVariante = Color(0xFF2C2C2C);
  static const Color bordeCabina = Color(0xFF2E343B);

  // Superficies claras (Referencia LightColorScheme de BusTrackerTheme.kt)
  static const Color papelEstacion = Color(0xFFFDF9F6);
  static const Color superficieClara = Color(0xFFFFFFFF);
  static const Color bordeClaro = Color(0xFFD7D7D7);

  // Tintas de texto
  static const Color tinta = Color(0xFF111111);
  static const Color tintaSecundaria = Color(0xFF52606D);
  static const Color tintaClara = Color(0xFFF5F7FA);
  static const Color tintaClaraSecundaria = Color(0xFFCAC4D0);

  // Acentos oficiales BusVeeret (Neón Cian + Púrpura secundario)
  static const Color rutaCian = Color(0xFF00B8D4);
  static const Color rutaCianCabina = Color(0xFF00E5FF);
  static const Color rutaCianFondo = Color(0xFF003C4A);
  static const Color purpuraMarca = Color(0xFF6200EE);

  // Estados operativos de tránsito
  static const Color turnoAmbar = Color(0xFFF59E0B);
  static const Color turnoAmbarCabina = Color(0xFFF59E0B);
  static const Color turnoAmbarFondo = Color(0xFF2C220F);

  static const Color operacionVerde = Color(0xFF1FA971);
  static const Color operacionVerdeFondo = Color(0xFF0E2A1E);

  static const Color alertaRoja = Color(0xFFCF6679);
  static const Color alertaRojaCabina = Color(0xFFCF6679);
  static const Color alertaRojaFondo = Color(0xFF33141B);
}
