"""PB-24: kiểm tra khung API trên PostgreSQL thật. Chạy khi `docker compose up` đang bật:

    docker compose exec backend python tests/test_api.py
"""
import io
import logging
import os
import sys
import time
from pathlib import Path
from typing import Annotated

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import psycopg
from fastapi import Query
from fastapi.testclient import TestClient

from app.db import TABLES, Db
from app.main import app


# Bốn API chỉ có trong bài kiểm tra này.
@app.get("/thu/so")
async def thu_so(so: Annotated[list[int], Query()]):
    return so


@app.get("/thu/hong")
async def thu_hong():
    raise RuntimeError("bí mật nội bộ")


@app.get("/thu/luu-hong")
async def thu_luu_hong(db: Db):
    # Ràng buộc hoãn tới lúc commit: hai câu lệnh đều chạy được, chỉ bước lưu cuối cùng mới báo lỗi.
    await db.execute("CREATE TEMP TABLE thu (x int UNIQUE DEFERRABLE INITIALLY DEFERRED) ON COMMIT DROP")
    await db.execute("INSERT INTO thu VALUES (1), (1)")
    return "đã lưu"


@app.get("/thu/mat-ket-noi")
async def thu_mat_ket_noi(db: Db):
    await db.execute("SELECT pg_terminate_backend(pg_backend_pid())")  # tự cắt kết nối đang dùng


URL = os.environ["DATABASE_URL"]


def goi(path: str, url: str = URL) -> tuple[int, dict]:
    """Bật ứng dụng với một CSDL, gọi một API, trả về mã HTTP và nội dung."""
    os.environ["DATABASE_URL"] = url
    with TestClient(app, raise_server_exceptions=False) as client:
        r = client.get(path)
    return r.status_code, r.json()


# 1. CSDL đủ các bảng trong schema.sql thì báo sẵn sàng.
assert goi("/health") == (200, {"status": "ok", "tables": TABLES})

# 2. Mọi lỗi có đúng hai trường code, message_vi (SRS mục 6.3), không lộ chi tiết bên trong
#    và không nhắc lại giá trị người dùng gửi, chỉ nêu trường nào sai.
#    Lỗi lúc lưu cũng phải tới được ứng dụng, không báo nhầm là 200.
log = io.StringIO()
logging.getLogger("uvicorn.error").addHandler(logging.StreamHandler(log))
for path, status, code, hint in (
    ("/khong-co", 404, "not_found", "404"),
    ("/thu/so?so=1&so=abc", 422, "invalid_input", "so.1"),
    ("/thu/hong", 500, "internal_error", ""),
    ("/thu/luu-hong", 500, "internal_error", ""),
    ("/thu/mat-ket-noi", 503, "db_unavailable", ""),
):
    got, body = goi(path)
    assert got == status and body["code"] == code, (path, got, body)
    assert set(body) == {"code", "message_vi"} and hint in body["message_vi"], (path, body)
    assert "bí mật" not in body["message_vi"] and "abc" not in body["message_vi"], (path, body)
assert "terminating connection" in log.getvalue(), "nguyên nhân lỗi CSDL phải có trong log của máy chủ"

# 3. CSDL chưa có bảng nào (CSDL tên "postgres" luôn trống): không được báo sẵn sàng.
got, body = goi("/health", URL.rsplit("/", 1)[0] + "/postgres")
assert got == 503 and body["code"] == "db_outdated", (got, body)

# 4. CSDL khởi động lại làm chết mọi kết nối mở sẵn: lời gọi kế tiếp vẫn phải chạy, không bắt người dùng thử lại.
os.environ["DATABASE_URL"] = URL + "?application_name=thu"
with TestClient(app) as client:
    assert client.get("/health").status_code == 200
    time.sleep(0.5)  # chờ pool mở đủ số kết nối
    with psycopg.connect(URL) as conn:
        killed = conn.execute("SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE application_name = 'thu'").rowcount
    start = time.perf_counter()
    got = client.get("/health").status_code
    assert killed >= 1 and got == 200, (killed, got, time.perf_counter() - start)

# 5. Không kết nối được CSDL: máy chủ vẫn bật, và báo lỗi sau vài giây chứ không để ứng dụng chờ mãi.
logging.getLogger("psycopg.pool").disabled = True  # cố ý kết nối hỏng, không cần in từng lần thử lại
os.environ["DATABASE_URL"] = "postgresql://weesay:weesay@127.0.0.1:1/weesay"
with TestClient(app) as client:
    start = time.perf_counter()
    r = client.get("/health")
    assert r.status_code == 503 and r.json()["code"] == "db_unavailable", (r.status_code, r.text)
    assert time.perf_counter() - start < 10

print("test_api OK")
