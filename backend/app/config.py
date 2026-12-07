from pathlib import Path
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    # App Settings
    APP_NAME: str = "PhishGuard API"
    APP_VERSION: str = "1.0.0"
    ENVIRONMENT: str = "development"
    DEBUG: bool = True
    HOST: str = "0.0.0.0"
    PORT: int = 8000

    # API Prefix
    API_V1_STR: str = "/v1"

    # Security & Rate Limiting
    RATE_LIMIT_PER_MINUTE: int = 30
    SSRF_PROTECTION_ENABLED: bool = True

    # Risk Decision Thresholds (Section 3 & 13 of PLAN.md)
    SAFE_THRESHOLD: float = 0.25
    DANGEROUS_THRESHOLD: float = 0.75
    MODEL_BLOCKLIST_THRESHOLD: float = 0.90
    BLOCKLIST_PROMOTION_REPORTS: int = 3

    # Timeouts & Limits
    GEMINI_TIMEOUT_SECONDS: float = 3.0
    STATIC_FETCH_TIMEOUT_SECONDS: float = 5.0
    STATIC_FETCH_MAX_SIZE_BYTES: int = 1024 * 1024  # 1 MB
    MAX_REDIRECT_HOPS: int = 8

    # External APIs
    GEMINI_API_KEY: str = ""
    SAFE_BROWSING_API_KEY: str = ""
    FIREBASE_PROJECT_ID: str = "phishguard-poc"
    FIREBASE_CREDENTIALS_JSON: str = ""
    FIREBASE_CREDENTIALS_PATH: str = ""

    # Cloudinary
    CLOUDINARY_CLOUD_NAME: str = ""
    CLOUDINARY_API_KEY: str = ""
    CLOUDINARY_API_SECRET: str = ""

    # Paths
    BASE_DIR: Path = Path(__file__).resolve().parent.parent
    ML_ARTIFACTS_DIR: Path = Path(__file__).resolve().parent / "ml" / "artifacts"
    METRICS_FILE: Path = Path(__file__).resolve().parent / "ml" / "metrics.json"

    model_config = SettingsConfigDict(
        env_file=Path(__file__).resolve().parent.parent.parent / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )


settings = Settings()
