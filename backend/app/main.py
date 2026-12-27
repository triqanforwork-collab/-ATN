"""PB-24: backend WeeSay. Chạy ở thư mục gốc: docker compose up. Giải thích từng phần: backend/README.md"""
import os
from contextlib import asynccontextmanager

import httpx2
import psycopg
from fastapi import FastAPI

from app import conversation
from app.db import TABLES, Db, create_pool
from app.errors import HANDLERS, ApiError, log
from app.seed import seed

AI_TIMEOUT = 12  # giây chờ tối đa của mỗi lời gọi Whisper, LLM (NFR-02)


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Phần trước yield chạy lúc máy chủ bật, ra khỏi async with (sau yield) là lúc máy chủ tắt."""
    for name in ("GROQ_API_KEY", "GEMINI_API_KEY", "GEMINI_MODEL"):
        if not os.environ.get(name):
            log.warning("Thiếu %s trong tệp .env nên chưa luyện nói được. Xem backend/README.md.", name)
    async with create_pool() as app.state.pool, httpx2.AsyncClient(timeout=AI_TIMEOUT) as app.state.http:
        try:
            async with app.state.pool.connection() as db:
                await seed(db)
        except psycopg.Error as e:  # CSDL tắt hoặc thiếu bảng: vẫn bật máy chủ để /health báo đúng nguyên nhân
            log.error("Chưa nạp được tình huống và prompt vào CSDL: %s", e)
        yield


app = FastAPI(title="WeeSay API", lifespan=lifespan, exception_handlers=HANDLERS)
app.include_router(conversation.router)


@app.get("/health")
async def health(db: Db):
    """Máy chủ và CSDL đã sẵn sàng chưa. Nằm ngoài /api/v1 vì ứng dụng không gọi."""
    result = await db.execute("SELECT count(*) AS tables FROM pg_tables WHERE schemaname = 'public'")
    tables = (await result.fetchone())["tables"]
    if tables != TABLES:
        raise ApiError(503, "db_outdated", f"CSDL có {tables} bảng, schema.sql có {TABLES} bảng. "
                                           "Cách xử lý: backend/README.md.")
    return {"status": "ok", "tables": tables}
