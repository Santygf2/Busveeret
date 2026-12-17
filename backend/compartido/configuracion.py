"""Configuración centralizada de los microservicios de Busveeret."""

from functools import lru_cache
from typing import Literal
from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Configuracion(BaseSettings):
    """Variables de entorno compartidas por todos los microservicios."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
        hide_input_in_errors=True,
    )

    entorno: str = "desarrollo"
    nivel_log: str = "INFO"
    modo_memoria: bool = False

    # PostgreSQL / Supabase
    database_url: str | None = None

    # Redis
    redis_url: str = "redis://localhost:6379/0"

    # JWT
    jwt_secreto: str = "cambiar-este-secreto-en-produccion-busveeret-2026"
    jwt_algoritmo: str = "HS256"
    jwt_minutos_acceso: int = 60
    jwt_dias_refresco: int = 7

    # OTP
    otp_ttl_segundos: int = Field(300, gt=0, le=900)
    otp_longitud: int = Field(6, ge=6, le=8)
    otp_reenvio_segundos: int = Field(30, ge=1, le=300)
    otp_intentos_maximos: int = Field(5, ge=1, le=10)
    otp_modo_entrega: Literal["local", "smtp"] = "local"
    smtp_host: str = ""
    smtp_puerto: int = Field(587, ge=1, le=65535)
    smtp_seguridad: Literal["starttls", "tls"] = "starttls"
    smtp_usuario: str = ""
    smtp_contrasena: str = ""
    smtp_remitente: str = ""
    smtp_nombre_remitente: str = "Busveeret"
    smtp_timeout_segundos: float = Field(10.0, gt=0, le=30)

    # Pasarela Wompi (Colombia)
    wompi_habilitado: bool = True
    wompi_verificar_transaccion: bool = False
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
    almacenamiento_url_base_mascotas: str = "http://localhost:8003/archivos"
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
    gemini_modelo: str = "gemini-3.5-flash-lite"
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
