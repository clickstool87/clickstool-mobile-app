from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .api import auth, messages, payments, profile
from .core.config import get_settings

settings = get_settings()
app = FastAPI(title="Clicksone API", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok", "service": "clicksone-api"}


@app.get("/api/v1/health")
def versioned_health() -> dict[str, str]:
    return {"status": "ok", "version": "v1"}


app.include_router(auth.router, prefix="/api/v1")
app.include_router(profile.router, prefix="/api/v1")
app.include_router(messages.router, prefix="/api/v1")
app.include_router(payments.router, prefix="/api/v1")
