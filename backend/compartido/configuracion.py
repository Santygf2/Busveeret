"""Configuración centralizada de los microservicios de Busveeret."""

from functools import lru_cache
from pydantic_settings import BaseSettings, SettingsConfigDict


class Configuracion(BaseSettings):
    """Variables de entorno compartidas por todos los microservicios."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    entorno: str = "desarrollo"
    nivel_log: str = "INFO"
    modo_memoria: bool = False

    # MongoDB
    mongodb_uri: str = "mongodb://localhost:27017"
    mongodb_base_datos: str = "busveeret"

    # Redis
    redis_url: str = "redis://localhost:6379/0"

    # JWT
    jwt_secreto: str = "cambiar-este-secreto-en-produccion-busveeret-2026"
    jwt_algoritmo: str = "HS256"
    jwt_minutos_acceso: int = 60
    jwt_dias_refresco: int = 7

    # OTP
    otp_ttl_segundos: int = 300
    otp_longitud: int = 6

    # Pasarela Wompi (Colombia)
    wompi_url_base: str = "https://sandbox.wompi.co/v1"
    wompi_llave_publica: str = "pub_test_reemplazar"
    wompi_llave_privada: str = "prv_test_reemplazar"
    wompi_secreto_eventos: str = "test_events_reemplazar"
    wompi_secreto_integridad: str = "test_integrity_reemplazar"
    wompi_monto_suscripcion_cop: int = 150000
    wompi_dias_vigencia_suscripcion: int = 30
    wompi_url_redireccion: str = "busveeret://pago-wompi/resultado"

    # OAuth
    oauth_google_client_id: str = ""
    oauth_apple_client_id: str = ""
    oauth_modo_pruebas: bool = True

    # Almacenamiento de archivos
    almacenamiento_proveedor: str = "local"
    almacenamiento_directorio_local: str = "./datos_locales/archivos"
    almacenamiento_url_base: str = "http://localhost:8001/archivos"

    # CORS
    cors_origenes: str = "*"

    # Motor de ruteo Open Source (OSRM o Valhalla)
    ruteo_motor: str = "osrm"  # osrm | valhalla
    ruteo_url_base: str = "http://localhost:5000"
    ruteo_velocidad_fallback_kmh: float = 22.0
    ruteo_usar_fallback_local: bool = True

    # Asistente IA de Transporte (Puerto Hexagonal: gemini | ollama_opensource)
    ia_proveedor: str = "gemini"
    gemini_api_key: str = ""
    gemini_modelo: str = "gemini-2.0-flash"
    gemini_url_base: str = "https://generativelanguage.googleapis.com/v1beta"
    ollama_url_base: str = "http://localhost:11434"
    ollama_modelo: str = "qwen2.5:7b"
    ia_rate_limit_por_minuto: int = 15
    ia_timeout_segundos: float = 15.0

    @property
    def lista_origenes_cors(self) -> list[str]:
        if self.cors_origenes.strip() == "*":
            return ["*"]
        return [o.strip() for o in self.cors_origenes.split(",") if o.strip()]


@lru_cache
def obtener_configuracion() -> Configuracion:
    """Retorna la instancia cacheada de configuración."""
    return Configuracion()
