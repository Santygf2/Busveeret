import 'package:material_ui/material_ui.dart';

/// Paleta de colores de Busveeret inspirada en señalética urbana y cabina de ruta.
///
/// Usa dos contextos deliberados:
/// - Modo cabina oscura ([asfalto]) para entorno de calle, conductor de bus y mapa.
/// - Modo estación diurna ([papelEstacion]) para formularios densos, pagos Wompi
///   y revisión documental en SuperAdmin.
abstract final class ColoresBusveeret {
  // Superficies de cabina oscura
  static const Color asfalto = Color(0xFF101418);
  static const Color superficieCabina = Color(0xFF181F26);
  static const Color bordeCabina = Color(0xFF2B3540);

  // Superficies de estación diurna
  static const Color papelEstacion = Color(0xFFF6F7F9);
  static const Color superficieClara = Color(0xFFFFFFFF);
  static const Color bordeClaro = Color(0xFFD9DFE6);

  // Tintas de texto
  static const Color tinta = Color(0xFF131920);
  static const Color tintaSecundaria = Color(0xFF52606D);
  static const Color tintaClara = Color(0xFFF2F5F8);
  static const Color tintaClaraSecundaria = Color(0xFF9AA5B1);

  // Acento protagonista (herencia Busveeret, usado con moderación)
  static const Color rutaCian = Color(0xFF009CB8);
  static const Color rutaCianCabina = Color(0xFF00E5FF);
  static const Color rutaCianFondo = Color(0xFFE4F7FA);

  // Estados operativos de tránsito
  static const Color turnoAmbar = Color(0xFFB45309);
  static const Color turnoAmbarCabina = Color(0xFFF59E0B);
  static const Color turnoAmbarFondo = Color(0xFFFEF3C7);

  static const Color operacionVerde = Color(0xFF158055);
  static const Color operacionVerdeFondo = Color(0xFFE3F7EE);

  static const Color alertaRoja = Color(0xFFC9342B);
  static const Color alertaRojaCabina = Color(0xFFF87171);
  static const Color alertaRojaFondo = Color(0xFFFDECEC);
}
