/// Configuración central de entorno para Busveeret Frontend.
///
/// Permite alternar entre los adaptadores HTTP contra los 4 microservicios FastAPI
/// (`8001` Auth/Core, `8002` Flota Bus, `8003` Particulares, `8004` Reportes/IA)
/// y el modo simulado local mientras se integran entornos.
abstract final class ConfiguracionEntorno {
  static const String urlApiAutenticacion = String.fromEnvironment(
    'URL_API_AUTENTICACION',
    defaultValue: 'http://127.0.0.1:8001',
  );

  static const String urlApiFlotaBus = String.fromEnvironment(
    'URL_API_FLOTA_BUS',
    defaultValue: 'http://127.0.0.1:8002',
  );

  static const String urlApiParticulares = String.fromEnvironment(
    'URL_API_PARTICULARES',
    defaultValue: 'http://127.0.0.1:8003',
  );

  static const String urlApiReportesIa = String.fromEnvironment(
    'URL_API_REPORTES_IA',
    defaultValue: 'http://127.0.0.1:8004',
  );

  /// Alias principal del entorno base (apunta a `autenticacion_core`).
  static const String urlBaseApi = String.fromEnvironment(
    'URL_API_BUSVEERET',
    defaultValue: urlApiAutenticacion,
  );

  /// Por defecto activo en desarrollo paralelo de Frontend; cambiar con
  /// `--dart-define=MODO_SIMULADO_BUSVEERET=false` al integrar con Backend.
  static const bool usarModoSimulado = bool.fromEnvironment(
    'MODO_SIMULADO_BUSVEERET',
    defaultValue: true,
  );
}
