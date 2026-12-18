"""FastAPI entry point. Run with: uvicorn app.main:app --reload"""

import logging

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import get_settings
from app.logging_config import setup_logging
from app.routers import assistant, auth, budgets, categories, health, tasks, transactions

settings = get_settings()
settings.check_production_safety()
setup_logging(settings.log_level)
logger = logging.getLogger("daybook")

app = FastAPI(title=settings.app_name, version=settings.app_version)

# CORS lets a web page (the app running in Chrome) call this server from another address.
# The Android app doesn't need it; browsers do.
if settings.cors_origin_list or settings.cors_origin_regex:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list,
        allow_origin_regex=settings.cors_origin_regex,
        allow_methods=["*"],
        allow_headers=["*"],
    )


@app.exception_handler(Exception)
async def unhandled_error(request: Request, exc: Exception) -> JSONResponse:
    # Log the details on the server; never leak them to the client.
    logger.exception("Unhandled error on %s %s", request.method, request.url.path)
    return JSONResponse(status_code=500, content={"detail": "Internal server error"})


app.include_router(health.router, prefix="/api/v1")
app.include_router(auth.router, prefix="/api/v1")
app.include_router(categories.router, prefix="/api/v1")
app.include_router(tasks.router, prefix="/api/v1")
app.include_router(transactions.router, prefix="/api/v1")
app.include_router(budgets.router, prefix="/api/v1")
app.include_router(assistant.router, prefix="/api/v1")
