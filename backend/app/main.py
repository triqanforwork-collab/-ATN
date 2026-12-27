"""PB-24: backend WeeSay. Chạy ở thư mục gốc: docker compose up. Giải thích từng phần: backend/README.md"""
import os
from contextlib import asynccontextmanager

import httpx2
import psycopg
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app import account, admin, admin_stats, conversation, llm, scenarios, summary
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
    for name, effect in (("JWT_SECRET", "máy chủ khởi động lại là mọi người phải đăng nhập lại"),
                         ("SMTP_USER", "chưa gửi được mã OTP qua email"),
                         ("SMTP_PASSWORD", "chưa gửi được mã OTP qua email"),
                         ("GOOGLE_CLIENT_ID", "chưa đăng nhập bằng Google được")):
        if not os.environ.get(name):
            log.warning("Thiếu %s trong tệp .env nên %s.", name, effect)
    if (model := os.environ.get("GEMINI_MODEL")) and model not in llm.PRICES:
        log.warning("Chưa có giá của %s trong llm.py nên chi phí ghi vào llm_calls là 0.", model)
    async with create_pool() as app.state.pool, httpx2.AsyncClient(timeout=AI_TIMEOUT) as app.state.http:
        try:
            async with app.state.pool.connection() as db:
                await seed(db)
        except psycopg.Error as e:  # CSDL tắt hoặc thiếu bảng: vẫn bật máy chủ để /health báo đúng nguyên nhân
            log.error("Chưa nạp được tình huống và prompt vào CSDL: %s", e)
        yield


app = FastAPI(title="WeeSay API", lifespan=lifespan, exception_handlers=HANDLERS)
app.include_router(account.router)
app.include_router(scenarios.router)
app.include_router(conversation.router)
app.include_router(summary.router)
app.include_router(admin.router)
app.include_router(admin_stats.router)
# Trình duyệt chặn trang web gọi sang máy chủ khác địa chỉ, trừ những trang được cho phép ở đây. Ứng dụng điện thoại không cần.
app.add_middleware(CORSMiddleware, allow_origins=os.environ.get("WEB_ORIGINS", "").split(","),
                   allow_methods=["*"], allow_headers=["*"])


@app.get("/health")
async def health(db: Db):
    """Máy chủ và CSDL đã sẵn sàng chưa. Nằm ngoài /api/v1 vì ứng dụng không gọi."""
    result = await db.execute("SELECT count(*) AS tables FROM pg_tables WHERE schemaname = 'public'")
    tables = (await result.fetchone())["tables"]
    if tables != TABLES:
        raise ApiError(503, "db_outdated", f"CSDL có {tables} bảng, schema.sql có {TABLES} bảng. "
                                           "Cách xử lý: backend/README.md.")
    return {"status": "ok", "tables": tables}
