/// Configuración central de entorno para Busveeret Frontend.
///
/// Permite alternar entre el adaptador HTTP contra los microservicios FastAPI
/// y el modo simulado local mientras Backend se desarrolla en paralelo.
abstract final class ConfiguracionEntorno {
  static const String urlBaseApi = String.fromEnvironment(
    'URL_API_BUSVEERET',
    defaultValue: 'http://localhost:8000',
  );

  /// Por defecto activo en desarrollo paralelo de Frontend; cambiar con
  /// `--dart-define=MODO_SIMULADO_BUSVEERET=false` al integrar con Backend.
  static const bool usarModoSimulado = bool.fromEnvironment(
    'MODO_SIMULADO_BUSVEERET',
    defaultValue: true,
  );
}
