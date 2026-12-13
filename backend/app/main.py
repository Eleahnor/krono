from fastapi import FastAPI, HTTPException
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from app.core.config import settings
from app.database.session import engine


app = FastAPI(
    title=settings.APP_NAME,
    description="API REST del sistema de agenda académica Krono",
    version="0.1.0",
)


@app.get("/")
def root():
    return {
        "application": "Krono",
        "version": "0.1.0",
        "status": "running",
    }


@app.get("/api/v1/health")
def health():
    return {
        "status": "ok",
        "environment": settings.APP_ENV,
    }


@app.get("/api/v1/health/database")
def database_health():
    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))

        return {
            "status": "ok",
            "database": "PostgreSQL",
            "connection": "successful",
        }

    except SQLAlchemyError:
        raise HTTPException(
            status_code=503,
            detail="Database connection unavailable",
        )