"""PB-42..PB-45, PB-47: kiểm tra API của web quản trị. Chạy khi `docker compose up` đang bật:

    docker compose exec backend python tests/test_admin.py

PostgreSQL là thật, trong CSDL riêng tên weesay_test_admin, nạp sẵn dữ liệu mẫu (sample_data.py) có số liệu biết trước.
"""
import asyncio
import io
import logging
import os
import re
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import httpx2
import psycopg

URL = os.environ["DATABASE_URL"]
TEST_URL = URL.rsplit("/", 1)[0] + "/weesay_test_admin"
os.environ |= {"DATABASE_URL": TEST_URL, "JWT_SECRET": "bi-mat-" * 6, "GEMINI_MODEL": "gemini-3.5-flash-lite"}

from sample_data import PASSWORD, fill

from app import conversation
from app.account import hasher
from app.db import SCHEMA
from app.main import app

with psycopg.connect(URL, autocommit=True) as conn:
    conn.execute("DROP DATABASE IF EXISTS weesay_test_admin WITH (FORCE)")
    conn.execute("CREATE DATABASE weesay_test_admin")
with psycopg.connect(TEST_URL) as conn:
    conn.execute(SCHEMA.read_text("utf-8"))
conversation.AUDIO_DIR = AUDIO = Path(tempfile.mkdtemp())
log = io.StringIO()
logging.getLogger("uvicorn.error").addHandler(logging.StreamHandler(log))

api = httpx2.AsyncClient(transport=httpx2.ASGITransport(app), base_url="http://thu/api/v1")


async def sql(query: str, *params) -> list[dict]:
    async with app.state.pool.connection() as db:
        result = await db.execute(query, params)
        return await result.fetchall() if result.description else []


async def call(method: str, path: str, token: str | None = None, **body) -> httpx2.Response:
    return await api.request(method, path, json=body, headers={"Authorization": f"Bearer {token}"} if token else {})


async def login(identifier: str) -> httpx2.Response:
    return await call("POST", "/auth/login", identifier=identifier, password=PASSWORD)


async def admin_login(identifier: str, password: str = PASSWORD) -> httpx2.Response:
    return await call("POST", "/admin/login", identifier=identifier, password=password)


def failed(r: httpx2.Response, status: int, code: str) -> bool:
    assert (r.status_code, r.json()["code"]) == (status, code) and r.json()["message_vi"], (r.status_code, r.text)
    return True


def ok(r: httpx2.Response, status: int = 200) -> dict:
    assert r.status_code == status, (r.status_code, r.text)
    return r.json() if r.content else {}


async def main() -> None:
    with psycopg.connect(TEST_URL) as conn:
        fill(conn)
        conn.execute("INSERT INTO users (role, full_name, email, password_hash, age_confirmed_at) "
                     "VALUES ('admin', 'Quản Trị', 'qt@example.com', %s, now())", [hasher.hash(PASSWORD)])

    # 1. TC-ADM-01: chỉ quản trị viên vào được. Người học, tài khoản khóa, không có tài khoản, sai mật khẩu nhận cùng một câu.
    r = ok(await admin_login("qt@example.com"))
    QT = r["token"]
    assert set(r["admin"]) == {"id", "full_name", "email"} and r["admin"]["full_name"] == "Quản Trị", r
    HV, HV2, QT_APP = [ok(await login(who))["token"] for who in ("mau01@example.com", "mau02@example.com", "qt@example.com")]
    denied = [await admin_login("mau01@example.com"), await admin_login("mau05@example.com"),
              await admin_login("khong@example.com"), await admin_login("qt@example.com", "sai-mat-khau")]
    assert all(failed(r, 401, "login_failed") for r in denied) and len({r.text for r in denied}) == 1
    assert "Email hoặc mật khẩu không đúng" in denied[0].text
    #    Sai 5 lần liên tiếp thì khóa như người học (NFR-04), kể cả khi mật khẩu đúng.
    for _ in range(4):
        await admin_login("qt@example.com", "sai-mat-khau")
    failed(await admin_login("qt@example.com"), 401, "login_failed")
    await sql("UPDATE users SET failed_logins = 0, login_locked_until = NULL")

    # 2. TC-NFR-07: quét mọi API quản trị đang có, nên API thêm sau này tự được kiểm tra. Không có token thì 401. Token người
    #    học, và token ứng dụng của chính quản trị viên (sống 30 ngày), thì 403.
    checked = 0
    for path, methods in app.openapi()["paths"].items():
        if path.startswith("/api/v1/admin/") and path != "/api/v1/admin/login":
            url = re.sub(r"\{\w+\}", "1", path.removeprefix("/api/v1"))
            for method in methods:
                checked += 1
                failed(await call(method.upper(), url), 401, "unauthorized")
                for token in (HV, QT_APP):
                    failed(await call(method.upper(), url, token), 403, "forbidden")

    # 3. TC-ADM-02: để yên 31 phút thì hết phiên, 29 phút thì còn. Phiên của ứng dụng người học không bị ảnh hưởng.
    async def idle(minutes: int) -> None:
        await sql("UPDATE users SET last_active_at = now() - make_interval(mins => %s)", minutes)

    await idle(29)
    ok(await call("GET", "/me", QT))
    await idle(31)
    failed(await call("GET", "/me", QT), 401, "unauthorized")
    ok(await call("GET", "/me", HV))
    #    Đăng nhập lại là có phiên mới. Đăng xuất thì token hết hiệu lực ngay.
    QT = ok(await admin_login("qt@example.com"))["token"]
    ok(await call("POST", "/auth/logout", QT), 204)
    failed(await call("GET", "/me", QT), 401, "unauthorized")
    QT = ok(await admin_login("qt@example.com"))["token"]

    print("test_admin OK")


async def run() -> None:
    async with app.router.lifespan_context(app):
        await main()


asyncio.run(run())
