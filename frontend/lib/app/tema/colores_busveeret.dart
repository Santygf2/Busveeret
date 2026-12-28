import 'package:material_ui/material_ui.dart';

/// Paleta refinada de BusVeeret: conserva la identidad cian/oscuro de la app
/// original pero calibrada para descanso visual, contraste suave y cero fatiga.
abstract final class ColoresBusveeret {
  // Superficies oscuras suaves (pizarra profunda sin deslumbramiento negro puro)
  static const Color asfalto = Color(0xFF0F141A);
  static const Color asfaltoDegradado = Color(0xFF131A22);
  static const Color superficieCabina = Color(0xFF161D26);
  static const Color superficieVariante = Color(0xFF1E2733);
  static const Color bordeCabina = Color(0xFF263241);

  // Superficies claras complementarias
  static const Color papelEstacion = Color(0xFFFDF9F6);
  static const Color superficieClara = Color(0xFFFFFFFF);
  static const Color bordeClaro = Color(0xFFD9DFE6);

  // Tintas de texto (blanco suave anti-halación + gris pizarra legible)
  static const Color tinta = Color(0xFF131920);
  static const Color tintaSecundaria = Color(0xFF52606D);
  static const Color tintaClara = Color(0xFFEEF2F6);
  static const Color tintaClaraSecundaria = Color(0xFF94A3B8);

  // Acento BusVeeret calibrado (cian oceánico sereno en lugar de neón estridente)
  static const Color rutaCian = Color(0xFF18A8C2);
  static const Color rutaCianCabina = Color(0xFF22B8CF);
  /// Cian para el tema claro: con blanco encima da 5,4:1 (WCAG AA pide 4,5:1).
  static const Color rutaCianClaro = Color(0xFF0E7490);
  static const Color rutaCianFondo = Color(0xFF122C34);
  static const Color purpuraMarca = Color(0xFF6E56CF);

  // Estados operativos sobrios
  static const Color turnoAmbar = Color(0xFFE0A030);
  static const Color turnoAmbarCabina = Color(0xFFE0A030);
  static const Color turnoAmbarFondo = Color(0xFF272115);

  static const Color operacionVerde = Color(0xFF2EB67D);
  static const Color operacionVerdeFondo = Color(0xFF132920);

  static const Color alertaRoja = Color(0xFFE06C75);
  static const Color alertaRojaCabina = Color(0xFFE88088);
  static const Color alertaRojaFondo = Color(0xFF2D191E);
}
