"""PB-42..PB-45, PB-47: kiểm tra API của web quản trị. Chạy khi `docker compose up` đang bật:

    docker compose exec backend python tests/test_admin.py

PostgreSQL là thật, trong CSDL riêng tên weesay_test_admin, nạp sẵn dữ liệu mẫu (sample_data.py) có số liệu biết trước.
"""
import asyncio
import csv
import io
import logging
import os
import re
import sys
import tempfile
from datetime import datetime, timedelta
from pathlib import Path
from unittest.mock import patch
from urllib.parse import urlencode
from zoneinfo import ZoneInfo

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import httpx2
import psycopg

URL = os.environ["DATABASE_URL"]
TEST_URL = URL.rsplit("/", 1)[0] + "/weesay_test_admin"
os.environ |= {"DATABASE_URL": TEST_URL, "JWT_SECRET": "bi-mat-" * 6, "GEMINI_MODEL": "gemini-3.5-flash-lite"}

from sample_data import PASSWORD, PER_DAY, fill

from app import conversation
from app.account import hasher
from app.db import SCHEMA
from app.main import app
from app.prompts import ANALYSIS_SYSTEM, ROLEPLAY_SYSTEM, prompt_problem

with psycopg.connect(URL, autocommit=True) as conn:
    conn.execute("DROP DATABASE IF EXISTS weesay_test_admin WITH (FORCE)")
    conn.execute("CREATE DATABASE weesay_test_admin")
with psycopg.connect(TEST_URL) as conn:
    conn.execute(SCHEMA.read_text("utf-8"))
conversation.AUDIO_DIR = AUDIO = Path(tempfile.mkdtemp())
log = io.StringIO()
logging.getLogger("uvicorn.error").addHandler(logging.StreamHandler(log))
access_log = io.StringIO()
logging.getLogger("uvicorn.access").addHandler(logging.StreamHandler(access_log))
logging.getLogger("uvicorn.access").setLevel(logging.INFO)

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


async def start(token: str, scenario_id: str) -> int:
    return ok(await call("POST", "/sessions", token, scenario_id=scenario_id, mode="practice"), 201)["session_id"]


async def snapshot(session_id: int) -> dict:
    return (await sql("SELECT scenario_snapshot AS s FROM sessions WHERE id = %s", session_id))[0]["s"]


async def count(table: str, user_id: int | None = None) -> int:
    return (await sql(f"SELECT count(*) AS n FROM {table}" + (" WHERE user_id = %s" if user_id else ""),
                      *([user_id] if user_id else [])))[0]["n"]


async def main() -> None:
    await sql("INSERT INTO users (role, full_name, email, password_hash, age_confirmed_at) "
              "VALUES ('admin', 'Quản Trị', 'qt@example.com', %s, now())", hasher.hash(PASSWORD))
    # Chưa có người học nào thì số liệu là 0, không phải lỗi.
    empty = ok(await admin_login("qt@example.com"))["token"]
    o = ok(await call("GET", "/admin/overview", empty))
    assert (o["users"], o["sessions"], o["modes"]) == ({"total": 0, "active": 0}, {"total": 0, "last_7_days": 0},
                                                       {"practice": 0, "simulation": 0}), o
    assert [d["count"] for d in o["sessions_by_day"]] == [0] * 14 and o["errors"] == [] and o["ai_cost_usd"] == 0

    assert ok(await call("GET", "/admin/llm/stats", empty)) == {"items": []}
    assert ok(await call("GET", "/admin/llm/calls", empty)) == {"items": [], "total": 0}

    with psycopg.connect(TEST_URL) as conn:
        fill(conn)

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

    assert checked
    #    Hạ quyền thì token quản trị đang mở cũng hết tác dụng.
    await sql("UPDATE users SET role = 'learner' WHERE email = 'qt@example.com'")
    failed(await call("GET", "/admin/scenarios", QT), 403, "forbidden")
    await sql("UPDATE users SET role = 'admin' WHERE email = 'qt@example.com'")
    ok(await call("GET", "/admin/scenarios", QT))
    assert await sql("SELECT * FROM admin_audit_log") == []

    #    Tìm người học bằng email thì email nằm trên đường dẫn: log truy cập của uvicorn không được ghi phần đó.
    logging.getLogger("uvicorn.access").info('%s - "%s %s HTTP/%s" %d', "1.2.3.4:5", "GET",
                                             "/api/v1/admin/users?q=mau01%40example.com&page=1", "1.1", 200)
    assert access_log.getvalue() == '1.2.3.4:5 - "GET /api/v1/admin/users HTTP/1.1" 200\n', access_log.getvalue()

    # 3. TC-ADM-02: để yên 31 phút thì hết phiên, 29 phút thì còn. Phiên của ứng dụng người học không bị ảnh hưởng.
    async def idle(minutes: int) -> None:
        await sql("UPDATE users SET last_active_at = now() - make_interval(mins => %s)", minutes)

    await idle(29)
    ok(await call("GET", "/me", QT))
    await idle(31)
    failed(await call("GET", "/me", QT), 401, "unauthorized")
    ok(await call("GET", "/me", HV))
    #    Chính quản trị viên dùng ứng dụng người học trên điện thoại thì tab quản trị bỏ quên không được sống lại.
    ok(await call("GET", "/me", QT_APP))
    ok(await login("qt@example.com"))
    failed(await call("GET", "/me", QT), 401, "unauthorized")
    #    Đăng nhập lại là có phiên mới. Đăng xuất thì token hết hiệu lực ngay.
    QT = ok(await admin_login("qt@example.com"))["token"]
    ok(await call("POST", "/auth/logout", QT), 204)
    failed(await call("GET", "/me", QT), 401, "unauthorized")
    QT = ok(await admin_login("qt@example.com"))["token"]

    # 4. TC-ADM-12: tổng quan. Mỗi phiên mẫu bắt đầu lúc 00:05 giờ Việt Nam nên tính ngày theo UTC là lệch.
    o = ok(await call("GET", "/admin/overview", QT))
    assert (o["users"], o["sessions"]) == ({"total": 32, "active": 30}, {"total": 41, "last_7_days": 15}), o
    assert [d["count"] for d in o["sessions_by_day"]] == PER_DAY, o["sessions_by_day"]
    today = datetime.now(ZoneInfo("Asia/Ho_Chi_Minh")).date()
    assert [d["date"] for d in o["sessions_by_day"]] == [(today - timedelta(days=13 - i)).isoformat() for i in range(14)]
    assert (o["modes"], o["visible_scenarios"]) == ({"practice": 26, "simulation": 15}, 15)
    assert [(e["type"], e["count"]) for e in o["errors"]] == [("article", 30), ("tense", 20), ("preposition", 10)]
    assert round(o["ai_cost_usd"], 6) == 0.0929, o["ai_cost_usd"]

    # 5. TC-ADM-14: xem lại phiên. Tính cả phiên chưa bấm Kết thúc (chưa có điểm), bỏ phiên chưa nói câu nào.
    async def sessions(**q) -> dict:
        return ok(await call("GET", "/admin/sessions?" + urlencode(q), QT))

    r = await sessions()
    assert (r["total"], len(r["items"])) == (41, 20)
    listed = r["items"] + (await sessions(page=2))["items"] + (await sessions(page=3))["items"]
    assert len({s["id"] for s in listed}) == 41
    assert [s["started_at"] for s in listed] == sorted((s["started_at"] for s in listed), reverse=True)
    assert [(await sessions(**q))["total"] for q in ({"mode": "simulation"}, {"mode": "practice"}, {"flagged": True})] == [15, 26, 0]
    failed(await call("GET", "/admin/sessions?mode=la", QT), 422, "invalid_input")
    assert set(listed[0]) == {"id", "started_at", "user_name", "scenario_title_vi", "mode", "turns", "score", "models", "flagged"}
    assert [s["score"] for s in listed].count(75) == 30 and [s["score"] for s in listed].count(None) == 11
    assert sum(s["turns"] for s in listed) == 101 and {s["flagged"] for s in listed} == {0}
    assert {m for s in listed for m in s["models"]} == {"gemini-3.5-flash-lite", "gpt-6-luna", "claude-haiku-5-5"}

    details = [ok(await call("GET", f"/admin/sessions/{s['id']}", QT)) for s in listed]
    turns = [t for d in details for t in d["turns"]]
    assert len(turns) == 101 and [t["feedback"] for t in turns].count(None) == 3
    assert [len(d["turns"]) for d in details] == [s["turns"] for s in listed]
    for t in turns:
        if t["feedback"] is None:
            assert t["raw"] is None and t["transcript"] and t["ai_reply"]
        else:
            assert t["raw"]["grammar"]["corrected"] == t["feedback"]["corrected"]
            assert len(t["raw"]["grammar"]["errors"]) == len(t["feedback"]["errors"])
            assert t["feedback"]["status"] == ("yellow" if t["feedback"]["errors"] or
                                               t["feedback"]["relevance"]["label"] != "relevant" else "green")
    failed(await call("GET", "/admin/sessions/999999", QT), 404, "not_found")
    unspoken = (await sql("SELECT id FROM sessions s WHERE NOT EXISTS (SELECT FROM turns WHERE session_id = s.id)"))[0]["id"]
    failed(await call("GET", f"/admin/sessions/{unspoken}", QT), 404, "not_found")
    #    Tên tình huống là tên lúc luyện, nên sửa hay xóa tình huống không làm phiên cũ đổi tên.
    old = listed[0]["scenario_title_vi"]
    await sql("UPDATE scenarios SET title_vi = 'Tên mới' WHERE title_vi = %s", old)
    assert (await sessions())["items"][0]["scenario_title_vi"] == old
    await sql("UPDATE scenarios SET title_vi = %s WHERE title_vi = 'Tên mới'", old)

    # 6. TC-ADM-15: theo dõi AI trong 30 ngày. Lời gọi thứ i có độ trễ 20 × i nên p50, p95 tính tay được.
    items = ok(await call("GET", "/admin/llm/stats", QT))["items"]
    assert [m["model"] for m in items] == ["gemini-3.5-flash-lite", "gpt-6-luna", "claude-haiku-5-5"]
    gemini, gpt, claude = items
    assert gemini | {"cost_usd": 0, "cost_per_1000_turns": 0} == {
        "model": "gemini-3.5-flash-lite", "is_primary": True, "warn": True, "calls": 100, "p50_ms": 1010, "p95_ms": 1901,
        "errors": 2, "timeouts": 1, "invalid_json": 0, "tokens_in": 97000, "tokens_out": 19400, "cost_usd": 0,
        "cost_per_1000_turns": 0}, gemini
    assert [gpt[k] for k in ("calls", "p50_ms", "p95_ms", "errors", "invalid_json", "warn", "is_primary")] == [
        60, 610, 1141, 0, 1, False, False]
    assert [claude[k] for k in ("calls", "p50_ms", "p95_ms", "warn")] == [40, 410, 761, False]
    #    Mỗi lượt nói gồm một lần nhập vai và một lần phân tích. Tiền của lời gọi hỏng vẫn tính; thiếu một loại thì để trống.
    assert (round(gemini["cost_per_1000_turns"], 4), round(gpt["cost_per_1000_turns"], 4)) == (1.2, 0.5138)
    assert claude["cost_per_1000_turns"] is None and round(sum(m["cost_usd"] for m in items), 6) == 0.0929

    r = ok(await call("GET", "/admin/llm/calls", QT))
    assert (r["total"], len(r["items"])) == (200, 20)
    assert set(r["items"][0]) == {"created_at", "model", "kind", "attempt", "status", "latency_ms", "tokens_in", "tokens_out",
                                  "cost_usd"}
    assert r["items"][0]["latency_ms"] == 20 and [c["created_at"] for c in r["items"]] == sorted(
        (c["created_at"] for c in r["items"]), reverse=True)

    #    TC-ADM-16: tệp CSV chỉ có số liệu, không có câu nói hay thông tin người học.
    r = await call("GET", "/admin/llm/calls.csv", QT)
    assert r.status_code == 200 and r.headers["content-type"] == "text/csv; charset=utf-8"
    rows = list(csv.reader(io.StringIO(r.content.decode("utf-8"))))
    assert rows[0] == "thoi_gian,mo_hinh,loai,do_tre_ms,token_vao,token_ra,chi_phi_usd,trang_thai".split(",")
    assert len(rows) == 201 and all(len(row) == 8 and row[0].endswith("+07:00") for row in rows[1:])
    newest = datetime.fromisoformat(rows[1][0])
    assert timedelta(0) < datetime.now(ZoneInfo("Asia/Ho_Chi_Minh")) - newest < timedelta(minutes=5), newest
    assert abs(sum(float(row[6]) for row in rows[1:]) - 0.0929) < 1e-9
    assert "mau" not in r.text and "@" not in r.text and "airport" not in r.text

    # ===== Từ đây có ghi: các bài chỉ đọc số liệu phải đứng trước =====

    # 7. Tình huống. TC-ADM-03, 04: thêm thì có trong danh sách, kể cả tình huống đang ẩn.
    items = ok(await call("GET", "/admin/scenarios", QT))["items"]
    assert len(items) == 15 and sum(s["sessions"] for s in items) == 41, items  # phiên không có lượt nói không tính
    moi = {"title_vi": " Mua SIM ", "title_en": "Buying a SIM card", "level": "A2", "goal": "travel",
           "description_vi": "Mua SIM ở sân bay", "ai_role": "shop assistant", "user_role": "traveller",
           "opening_line": "Hi! Need a SIM?", "target_vocab": ["menu", "Menu", "bill"],
           "milestones": ["Chào hỏi", "Hỏi giá"], "common_error_types": ["article"], "ai_facts": "A SIM costs 10 dollars."}
    r = ok(await call("POST", "/admin/scenarios", QT, **moi), 201)
    assert (r["id"], r["title_vi"], r["status"], r["sessions"]) == ("buying_a_sim_card", "Mua SIM", "visible", 0), r
    assert r["milestones"] == [{"id": "m1", "description_vi": "Chào hỏi"}, {"id": "m2", "description_vi": "Hỏi giá"}]
    assert r["target_vocab"] == ["menu", "bill"] and r["ai_facts"] == moi["ai_facts"]
    assert ok(await call("GET", "/admin/scenarios", QT))["items"][0] == r  # mới sửa đứng trước
    assert ok(await call("POST", "/admin/scenarios", QT, **moi), 201)["id"] == "buying_a_sim_card_2"
    assert ok(await call("POST", "/admin/scenarios", QT, **moi | {"title_en": "買い物"}), 201)["id"] == "scenario"
    assert ok(await call("POST", "/admin/scenarios", QT, **moi | {"title_en": "Café & Crêpe!"}), 201)["id"] == "cafe_crepe"

    #    TC-ADM-05: thiếu từng trường bắt buộc, hoặc chỉ có 1 mốc thì không lưu và nêu đúng trường.
    before = (await sql("SELECT count(*) AS n FROM scenarios"))[0]["n"]
    for field, value in [(f, "  ") for f in ("title_vi", "title_en", "description_vi", "ai_role", "user_role", "opening_line")] + [
            ("target_vocab", []), ("target_vocab", [" "]), ("milestones", ["một"]), ("milestones", ["một", " "]), ("level", "C1"),
            ("goal", "study"), ("common_error_types", ["la"]), ("title_vi", "x" * 101)]:
        r = await call("POST", "/admin/scenarios", QT, **moi | {field: value})
        assert failed(r, 422, "invalid_input") and field in r.json()["message_vi"], r.text
        failed(await call("PUT", "/admin/scenarios/buying_a_sim_card", QT, **moi | {field: value}), 422, "invalid_input")
    assert (await sql("SELECT count(*) AS n FROM scenarios"))[0]["n"] == before

    #    TC-ADM-06, 07, 08: sửa, ẩn, xóa chỉ áp dụng cho phiên mới, phiên cũ còn nguyên.
    sid = await start(HV, "restaurant_order")
    old = await snapshot(sid)
    r = ok(await call("PUT", "/admin/scenarios/restaurant_order", QT, **moi))
    assert r["id"] == "restaurant_order" and r["opening_line"] == moi["opening_line"] and r["sessions"] > 0
    assert await snapshot(sid) == old and old["opening_line"] != moi["opening_line"]
    assert (await snapshot(await start(HV, "restaurant_order")))["opening_line"] == moi["opening_line"]
    for status, code in (("hidden", 404), ("visible", 201), ("deleted", 404)):
        ok(await call("PATCH", "/admin/scenarios/restaurant_order/status", QT, status=status), 204)
        r = await call("POST", "/sessions", HV, scenario_id="restaurant_order", mode="practice")
        assert r.status_code == code, (status, r.text)
        shown = "restaurant_order" in [s["id"] for s in ok(await call("GET", "/scenarios", HV))]
        assert shown == (status == "visible")
        shown = "restaurant_order" in [s["id"] for s in ok(await call("GET", "/admin/scenarios", QT))["items"]]
        assert shown == (status != "deleted")
    assert await snapshot(sid) == old
    #    Đã xóa hoặc không có thì không sửa, không hiện lại được.
    for scenario_id in ("restaurant_order", "khong_co"):
        failed(await call("PATCH", f"/admin/scenarios/{scenario_id}/status", QT, status="visible"), 404, "not_found")
        failed(await call("PUT", f"/admin/scenarios/{scenario_id}", QT, **moi), 404, "not_found")
    failed(await call("PATCH", "/admin/scenarios/hotel_checkin/status", QT, status="la"), 422, "invalid_input")
    logged = await sql("SELECT a.action, a.before, a.after, u.email FROM admin_audit_log a JOIN users u ON u.id = a.admin_id "
                       "WHERE target_id = 'restaurant_order' ORDER BY a.id")
    assert [r["action"] for r in logged] == ["scenario.update"] + ["scenario.status"] * 3
    assert logged[0]["before"]["opening_line"] == old["opening_line"] and logged[0]["after"]["opening_line"] == moi["opening_line"]
    assert (logged[1]["before"], logged[1]["after"]) == ({"status": "visible"}, {"status": "hidden"})

    # 8. Người dùng. TC-ADM-09: 20 dòng một trang, không tính quản trị viên, người vừa hoạt động đứng trước.
    async def users(**q) -> dict:
        return ok(await call("GET", "/admin/users?" + urlencode(q), QT))

    r = await users()
    assert (r["total"], len(r["items"])) == (32, 20) and len((await users(page=2))["items"]) == 12
    both = r["items"] + (await users(page=2))["items"]
    assert len({u["id"] for u in both}) == 32 and [u["last_active_at"] for u in both] == sorted(
        (u["last_active_at"] for u in both), reverse=True)
    assert (await users(page=9)) == {"items": [], "total": 32} and len((await users(page_size=100))["items"]) == 32
    for q, n in (("ĐẶNG", 1), ("mau03@", 1), ("0900 000 025", 1), ("900000025", 1), ("+84 900.000.025", 1), ("100%", 0), ("_", 0),
                 ("người mẫu", 31), ("0", 12)):
        assert (await users(q=q))["total"] == n, (q, await users(q=q))
    assert (await users(level="B1", status="locked"))["total"] == 1 and (await users(status="active"))["total"] == 30
    for bad in ({"page": 0}, {"page_size": 101}, {"level": "C1"}, {"status": "la"}):
        failed(await call("GET", "/admin/users?" + urlencode(bad), QT), 422, "invalid_input")
    shown = {u["full_name"]: u for u in both}
    assert (shown["Người mẫu 25"]["contact"], shown["Người mẫu 25"]["provider"]) == ("+84900000025", "phone")
    assert [shown[n]["provider"] for n in ("Người mẫu 01", "Người mẫu 29")] == ["email", "google"]
    assert shown["Người mẫu 02"]["sessions"] == await count("sessions", shown["Người mẫu 02"]["id"])
    assert set(shown["Người mẫu 01"]) == {"id", "full_name", "contact", "provider", "level", "goal", "sessions", "last_active_at",
                                          "is_locked"}

    #    TC-ADM-10: khóa là phiên đang mở hết hiệu lực; mở khóa thì dữ liệu còn nguyên.
    hv, qt = shown["Người mẫu 01"]["id"], (await sql("SELECT id FROM users WHERE role = 'admin'"))[0]["id"]
    before = await count("sessions", hv)
    ok(await call("PATCH", f"/admin/users/{hv}", QT, is_locked=True), 204)
    failed(await call("GET", "/me", HV), 401, "unauthorized")
    failed(await login("mau01@example.com"), 401, "login_failed")
    assert (await users(q="mau01@"))["items"][0]["is_locked"] is True
    ok(await call("PATCH", f"/admin/users/{hv}", QT, is_locked=False), 204)
    failed(await call("GET", "/me", HV), 401, "unauthorized")  # phiên cũ không sống lại
    ok(await login("mau01@example.com"))
    assert await count("sessions", hv) == before > 0
    #    Không khóa, không xóa được quản trị viên từ đây.
    for user_id in (qt, 999999):
        failed(await call("PATCH", f"/admin/users/{user_id}", QT, is_locked=True), 404, "not_found")
        failed(await call("DELETE", f"/admin/users/{user_id}", QT), 404, "not_found")

    #    TC-ADM-11: xóa cả bản ghi âm. Xóa tệp hỏng thì tài khoản còn nguyên để làm lại, không sót bản ghi âm mà không ai biết.
    (AUDIO / str(hv)).mkdir()
    (AUDIO / str(hv) / "1-1.m4a").write_bytes(b"am thanh")
    with patch("app.account.shutil.rmtree", side_effect=OSError):
        failed(await call("DELETE", f"/admin/users/{hv}", QT), 500, "delete_failed")
    assert await count("sessions", hv) == before
    calls = await count("llm_calls")
    ok(await call("DELETE", f"/admin/users/{hv}", QT), 204)
    assert not (AUDIO / str(hv)).exists() and await count("sessions", hv) == 0 and await count("llm_calls") == calls
    assert (await users())["total"] == 31
    ok(await call("DELETE", f"/admin/users/{shown['Người mẫu 32']['id']}", QT), 204)  # chưa có bản ghi âm nào cũng xóa được
    logged = await sql("SELECT action, target_id, before, after FROM admin_audit_log WHERE target_type = 'user' ORDER BY id")
    assert [r["action"] for r in logged] == ["user.lock", "user.unlock", "user.delete", "user.delete"]
    assert (logged[0]["before"], logged[0]["after"], logged[2]["before"]) == ({"is_locked": False}, {"is_locked": True}, None)
    assert "mau01" not in str(logged) and "Người mẫu" not in str(logged)

    # 9. TC-ADM-13: đánh dấu góp ý sai để xem lại, bỏ được. Lượt AI chưa chấm thì không có góp ý nào để đánh dấu.
    async def detail(session_id: int) -> list[dict]:
        return ok(await call("GET", f"/admin/sessions/{session_id}", QT))["turns"]

    two = await sql("SELECT t.id, t.session_id FROM feedback f JOIN turns t ON t.id = f.turn_id ORDER BY t.id LIMIT 2")
    graded, session_id = two[0]["id"], two[0]["session_id"]
    ungraded = (await sql("SELECT id FROM turns t WHERE NOT EXISTS (SELECT FROM feedback WHERE turn_id = t.id) LIMIT 1"))[0]["id"]
    ok(await call("PUT", f"/admin/turns/{graded}/flag", QT, note="  bắt lỗi câu đúng "), 204)
    r = await sessions(flagged=True)
    assert (r["total"], r["items"][0]["id"], r["items"][0]["flagged"]) == (1, session_id, 1)
    shown = {t["turn_id"]: t["flag"] for t in await detail(session_id)}
    assert (shown[graded]["note"], shown[graded]["by"]) == ("bắt lỗi câu đúng", "Quản Trị") and shown[graded]["at"], shown
    assert shown[two[1]["id"]] is None
    review = ok(await call("GET", "/admin/overview", QT))["flagged"]
    assert [(f["session_id"], f["turns"]) for f in review] == [(session_id, 1)]
    assert set(review[0]) == {"session_id", "user_name", "scenario_title_vi", "turns"}
    #    Đánh dấu lại là sửa ghi chú; được để trống ghi chú.
    ok(await call("PUT", f"/admin/turns/{graded}/flag", QT, note=""), 204)
    assert {t["turn_id"]: t["flag"] for t in await detail(session_id)}[graded]["note"] is None
    failed(await call("PUT", f"/admin/turns/{graded}/flag", QT, note="a" * 501), 422, "invalid_input")
    for method in ("PUT", "DELETE"):
        for turn_id in (ungraded, 999999):
            failed(await call(method, f"/admin/turns/{turn_id}/flag", QT, note=""), 404, "not_found")
    ok(await call("DELETE", f"/admin/turns/{graded}/flag", QT), 204)
    assert all(t["flag"] is None for t in await detail(session_id)) and (await sessions(flagged=True))["total"] == 0
    assert ok(await call("GET", "/admin/overview", QT))["flagged"] == []
    logged = await sql("SELECT action, target_id, before, after FROM admin_audit_log WHERE target_type = 'turn' ORDER BY id")
    assert [r["action"] for r in logged] == ["feedback.flag", "feedback.flag", "feedback.unflag"]
    assert (logged[0]["before"], logged[0]["after"]) == ({"flagged": False}, {"flagged": True})
    assert "bắt lỗi" not in str(logged)

    # 10. TC-ADM-18: prompt theo phiên bản. Prompt hỏng thì mọi lượt nói của phiên mới đều hỏng, nên phải chặn lúc lưu.
    assert prompt_problem("roleplay", ROLEPLAY_SYSTEM) is None and prompt_problem("analysis", ANALYSIS_SYSTEM) is None
    for bad, hint in ((ROLEPLAY_SYSTEM + "{abc}", "{abc}"), (ROLEPLAY_SYSTEM.replace("{ai_facts}", ""), "{ai_facts}"),
                      (ROLEPLAY_SYSTEM + "{level.__class__}", "{level.__class__}"), (ROLEPLAY_SYSTEM + "{level!r}", "{level!r}"),
                      (ROLEPLAY_SYSTEM + "{level:>9999999}", "{level:>9999999}"), (ROLEPLAY_SYSTEM + "{", "ngoặc"),
                      (ROLEPLAY_SYSTEM + "}", "ngoặc"), (ROLEPLAY_SYSTEM + "{}", "{}"), (ROLEPLAY_SYSTEM + "{0}", "{0}")):
        assert hint in (prompt_problem("roleplay", bad) or ""), (bad[-30:], prompt_problem("roleplay", bad))
    assert prompt_problem("roleplay", ROLEPLAY_SYSTEM + " {{ok}}") is None  # ngoặc nhọn viết đôi là chữ thường
    assert "{transcript}" in prompt_problem("analysis", ANALYSIS_SYSTEM + "{transcript}")
    assert prompt_problem("analysis", ANALYSIS_SYSTEM + '{"errors": []}') is None  # ví dụ JSON trong prompt là hợp lệ

    prompts = ok(await call("GET", "/admin/prompts", QT))["items"]
    assert {(p["kind"], p["version"], p["is_active"]) for p in prompts} == {("roleplay", 1, True), ("analysis", 1, True)}
    assert set(prompts[0]) == {"id", "kind", "version", "content", "note", "is_active", "created_at"}
    v1 = next(p["id"] for p in prompts if p["kind"] == "roleplay")
    new = {"kind": "roleplay", "content": ROLEPLAY_SYSTEM + "\n8. Be friendly.", "note": "Thân thiện hơn"}
    r = ok(await call("POST", "/admin/prompts", QT, **new), 201)
    assert (r["version"], r["is_active"], r["note"]) == (2, False, "Thân thiện hơn"), r
    v2 = r["id"]
    #     Chưa sửa gì, hoặc bấm Lưu hai lần, thì không đẻ thêm phiên bản.
    for content in (ROLEPLAY_SYSTEM, new["content"] + "\n"):
        failed(await call("POST", "/admin/prompts", QT, **new | {"content": content}), 409, "unchanged")
    twice = await asyncio.gather(*[call("POST", "/admin/prompts", QT, **new | {"content": ROLEPLAY_SYSTEM + " Hi."})
                                   for _ in range(2)])
    assert sorted(r.status_code for r in twice) == [201, 409]
    failed(await call("POST", "/admin/prompts", QT, **new | {"content": ROLEPLAY_SYSTEM + "{abc}"}), 422, "invalid_prompt")
    failed(await call("POST", "/admin/prompts", QT, **new | {"content": "  "}), 422, "invalid_input")
    failed(await call("POST", "/admin/prompts", QT, **new | {"kind": "la"}), 422, "invalid_input")

    #     Phiên đang luyện giữ prompt lúc bắt đầu, phiên mới dùng bản vừa đổi. Lúc nào cũng đúng một bản đang dùng.
    async def roleplay_prompt(session: int) -> int:
        return (await sql("SELECT roleplay_prompt_id AS id FROM sessions WHERE id = %s", session))[0]["id"]

    open_scenario = (await sql("SELECT id FROM scenarios WHERE status = 'visible' LIMIT 1"))[0]["id"]
    old = await start(HV2, open_scenario)
    for target in (v2, v1, v2):
        ok(await call("PUT", f"/admin/prompts/{target}/active", QT), 204)
        assert [p["id"] for p in await sql("SELECT id FROM prompt_versions WHERE kind = 'roleplay' AND is_active")] == [target]
    assert await roleplay_prompt(old) == v1 and await roleplay_prompt(await start(HV2, open_scenario)) == v2
    assert len([p for p in ok(await call("GET", "/admin/prompts", QT))["items"] if p["is_active"]]) == 2
    failed(await call("PUT", "/admin/prompts/999999/active", QT), 404, "not_found")
    logged = await sql("SELECT action, before, after FROM admin_audit_log WHERE target_type = 'prompt' ORDER BY id")
    assert [r["action"] for r in logged] == ["prompt.create"] * 2 + ["prompt.activate"] * 3
    assert logged[0]["after"] == {"kind": "roleplay", "version": 2, "note": "Thân thiện hơn"}
    assert (logged[2]["before"], logged[2]["after"]) == ({"kind": "roleplay", "version": 1}, {"kind": "roleplay", "version": 2})

    print("test_admin OK")


async def run() -> None:
    async with app.router.lifespan_context(app):
        await main()


asyncio.run(run())
