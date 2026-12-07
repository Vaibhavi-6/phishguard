from fastapi import APIRouter
from backend.app.config import settings
from backend.app.models.schemas import HealthResponse

router = APIRouter(tags=["Health"])


@router.get("/health", response_model=HealthResponse)
async def health_check():
    """Health check endpoint to verify backend service availability."""
    models_dir = settings.ML_ARTIFACTS_DIR
    models_exist = models_dir.exists() and any(models_dir.glob("*.joblib"))
    return HealthResponse(
        status="ok",
        version=settings.APP_VERSION,
        environment=settings.ENVIRONMENT,
        models_loaded=models_exist,
    )
