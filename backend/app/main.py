import logging
from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from backend.app.config import settings
from backend.app.routers import blocklist, guard, health, link, metrics, report, text

# Setup logging
logging.basicConfig(
    level=logging.INFO if not settings.DEBUG else logging.DEBUG,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("phishguard")


@asynccontextmanager
async def lifespan(app: FastAPI):
    logger.info("Initializing %s v%s...", settings.APP_NAME, settings.APP_VERSION)
    # Ensure artifacts directory exists
    settings.ML_ARTIFACTS_DIR.mkdir(parents=True, exist_ok=True)
    yield
    logger.info("Shutting down %s...", settings.APP_NAME)


app = FastAPI(
    title=settings.APP_NAME,
    version=settings.APP_VERSION,
    description="Backend API for PhishGuard - Real-time AI Phishing Detection & Prevention",
    lifespan=lifespan,
)

# Enable CORS for Flutter mobile/web
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


from backend.app.routers import blocklist, deepscan, guard, health, link, metrics, qr, report, sandbox, text, voice

# Root level health check for cloud probes & phone connectivity test
app.include_router(health.router)

# Versioned API routes under /v1
app.include_router(health.router, prefix=settings.API_V1_STR)
app.include_router(link.router, prefix=settings.API_V1_STR)
app.include_router(text.router, prefix=settings.API_V1_STR)
app.include_router(voice.router, prefix=settings.API_V1_STR)
app.include_router(qr.router, prefix=settings.API_V1_STR)
app.include_router(deepscan.router, prefix=settings.API_V1_STR)
app.include_router(sandbox.router, prefix=settings.API_V1_STR)
app.include_router(blocklist.router, prefix=settings.API_V1_STR)
app.include_router(metrics.router, prefix=settings.API_V1_STR)
app.include_router(report.router, prefix=settings.API_V1_STR)
app.include_router(guard.router, prefix=settings.API_V1_STR)

# Also expose without /v1 prefix for backwards compatibility
app.include_router(link.router)
app.include_router(text.router)
app.include_router(voice.router)
app.include_router(qr.router)
app.include_router(deepscan.router)
app.include_router(blocklist.router)
app.include_router(metrics.router)
app.include_router(report.router)
app.include_router(guard.router)


@app.get("/")
async def root():
    return {
        "app": settings.APP_NAME,
        "version": settings.APP_VERSION,
        "docs": "/docs",
        "health": "/health",
    }
