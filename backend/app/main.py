"""PB-24: backend WeeSay. Chạy ở thư mục gốc: docker compose up. Giải thích từng phần: backend/README.md"""
from contextlib import asynccontextmanager

from fastapi import FastAPI

from app.db import TABLES, Db, create_pool
from app.errors import HANDLERS, ApiError


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Phần trước yield chạy lúc máy chủ bật, ra khỏi async with (sau yield) là lúc máy chủ tắt."""
    async with create_pool() as app.state.pool:
        yield


app = FastAPI(title="WeeSay API", lifespan=lifespan, exception_handlers=HANDLERS)


@app.get("/health")
async def health(db: Db):
    """Máy chủ và CSDL đã sẵn sàng chưa. Nằm ngoài /api/v1 vì ứng dụng không gọi."""
    result = await db.execute("SELECT count(*) AS tables FROM pg_tables WHERE schemaname = 'public'")
    tables = (await result.fetchone())["tables"]
    if tables != TABLES:
        raise ApiError(503, "db_outdated", f"CSDL có {tables} bảng, schema.sql có {TABLES} bảng. "
                                           "Cách xử lý: backend/README.md.")
    return {"status": "ok", "tables": tables}
