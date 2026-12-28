"""PB-26, PB-27, PB-28, PB-30, PB-33, PB-34: kiểm tra danh sách tình huống, một lượt nói từ gửi tệp ghi âm tới lấy góp ý,
kể cả lúc AI hỏng rồi thử lại, và tổng kết phiên. Chạy khi `docker compose up` đang bật:

    docker compose exec backend python tests/test_conversation.py

PostgreSQL là thật, trong CSDL riêng tên weesay_test nên không đụng dữ liệu đang dùng. Whisper và Gemini là bản giả:
không tốn lượt gọi, và giả được cả lúc chúng hỏng.
"""
import asyncio
import io
import json
import logging
import os
import sys
import tempfile
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import httpx2
import psycopg

URL = os.environ["DATABASE_URL"]
TEST_URL = URL.rsplit("/", 1)[0] + "/weesay_test"
os.environ |= {"DATABASE_URL": TEST_URL, "GROQ_API_KEY": "khoa-groq", "GEMINI_API_KEY": "khoa-gemini",
               "GEMINI_MODEL": "gemini-3.5-flash-lite"}

from app import conversation, llm
from app.auth import current_user
from app.db import SCHEMA
from app.main import app
from app.seed import SCENARIOS, seed

with psycopg.connect(URL, autocommit=True) as conn:
    conn.execute("DROP DATABASE IF EXISTS weesay_test WITH (FORCE)")
    conn.execute("CREATE DATABASE weesay_test")
with psycopg.connect(TEST_URL) as conn:
    conn.execute(SCHEMA.read_text("utf-8"))
conversation.AUDIO_DIR = Path(tempfile.mkdtemp())
llm.RETRY_DELAY = 0  # đỡ phải chờ giữa hai lần thử
log = io.StringIO()
logging.getLogger("uvicorn.error").addHandler(logging.StreamHandler(log))

# ===== Whisper và Gemini giả =====
# Câu trả lời sắp tới của "whisper", "roleplay", "analysis": dữ liệu, httpx2.Response hoặc ngoại lệ.
# Một danh sách thì mỗi lời gọi lấy một phần tử.
answers = {}
calls = []  # các lời gọi đã nhận: (tên dịch vụ, httpx2.Request)
gates = {}  # tên dịch vụ -> asyncio.Event: dịch vụ chờ mở cổng rồi mới trả lời
USAGE = {"promptTokenCount": 1000, "cachedContentTokenCount": 400, "candidatesTokenCount": 150, "thoughtsTokenCount": 50}


async def fake_ai(request: httpx2.Request) -> httpx2.Response:
    if request.url.host == "api.groq.com":
        who = "whisper"
    else:
        who = "analysis" if "responseJsonSchema" in json.loads(request.content)["generationConfig"] else "roleplay"
    calls.append((who, request))
    if who in gates:
        await gates[who].wait()
    answer = answers[who].pop(0) if isinstance(answers[who], list) else answers[who]
    if isinstance(answer, Exception):
        raise answer
    if isinstance(answer, httpx2.Response):
        return answer
    if who == "whisper":
        return httpx2.Response(200, json=answer)
    text = answer if isinstance(answer, str) else json.dumps(answer, ensure_ascii=False)
    return httpx2.Response(200, json={"candidates": [{"content": {"parts": [{"text": text}]}}], "usageMetadata": USAGE})


def heard(text: str, duration: float = 3, end: float = 3) -> dict:
    """Thứ Whisper trả về. end là lúc đoạn cuối kết thúc. Mỗi từ nửa giây, tức 120 từ/phút."""
    words = [{"word": w, "start": i / 2, "end": i / 2 + 0.5} for i, w in enumerate(text.split())]
    return {"text": " " + text, "duration": duration, "words": words, "segments": [{"start": 0, "end": end, "text": text}]}


def graded(turn: str, errors=(), label="relevant", used=(), milestones=()) -> dict:
    """Thứ LLM phân tích trả về."""
    return {"grammar": {"errors": list(errors), "corrected": turn}, "relevance": {"label": label, "reason_vi": "Lý do."},
            "vocab": {"used": list(used)}, "milestones_reached": list(milestones), "praise_vi": "Bạn nói rõ ý."}


def error(span: str, correction: str, affects_meaning: bool, kind="other") -> dict:
    return {"span": span, "correction": correction, "type": kind, "needs_context": False,
            "affects_meaning": affects_meaning, "explanation_vi": "Giải thích."}


# ===== Gọi API như ứng dụng =====
api = httpx2.AsyncClient(transport=httpx2.ASGITransport(app), base_url="http://thu/api/v1")
me = {}  # người đang gọi


async def sql(query: str, *params) -> list[dict]:
    async with app.state.pool.connection() as db:
        result = await db.execute(query, params)
        return await result.fetchall() if result.description else []


async def start(scenario="restaurant_order", mode="practice") -> httpx2.Response:
    return await api.post("/sessions", json={"scenario_id": scenario, "mode": mode})


async def speak(session_id: int, turn_no: int, audio=b"am thanh", name="ten rieng.m4a") -> httpx2.Response:
    return await api.post(f"/sessions/{session_id}/turns", data={"turn_no": turn_no}, files={"audio": (name, audio)})


async def retry(turn_id: int) -> httpx2.Response:
    return await api.post(f"/turns/{turn_id}/retry")


async def tried(turn_id: int, kind: str) -> list[tuple[int, str]]:
    """Các lần gọi LLM đã ghi vào llm_calls của một lượt: (lần thứ mấy, kết quả)."""
    rows = await sql("SELECT attempt, status FROM llm_calls WHERE turn_id = %s AND kind = %s::llm_call_kind ORDER BY id",
                     turn_id, kind)
    return [(row["attempt"], row["status"]) for row in rows]


async def feedback(turn_id: int) -> httpx2.Response:
    """Hỏi góp ý tới khi hết 202, như ứng dụng làm."""
    while (r := await api.get(f"/turns/{turn_id}/feedback")).status_code == 202:
        await asyncio.sleep(0.01)
    return r


async def until(condition) -> None:
    async with asyncio.timeout(3):
        while not condition():
            await asyncio.sleep(0.01)


def failed(r: httpx2.Response, status: int, code: str) -> bool:
    assert (r.status_code, r.json()["code"]) == (status, code) and r.json()["message_vi"], (r.status_code, r.text)
    return True


async def main() -> None:
    global me, answers, gates
    learner, other = [(await sql("INSERT INTO users (full_name, email, password_hash, age_confirmed_at, consent_at) "
                                 "VALUES ('Người học', %s, 'x', now(), now()) RETURNING id, consent_at", email))[0]
                      for email in ("mot@example.com", "hai@example.com")]

    # 1. Chưa đăng nhập thì không ai vào được.
    for r in (await api.get("/scenarios"), await api.get("/scenarios/restaurant_order"), await start(), await speak(1, 1),
              await api.get("/turns/1/feedback"), await retry(1), await api.post("/sessions/1/end"),
              await api.get("/sessions"), await api.get("/sessions/1")):
        failed(r, 401, "unauthorized")
    app.dependency_overrides[current_user] = lambda: me  # từ đây bài kiểm tra tự chọn người gọi
    me = learner

    # 1b. Danh sách đủ 15 tình huống, dễ trước. Chi tiết đúng với tệp nguồn nhưng không lộ thông tin chỉ dành cho AI.
    #     Tình huống bị ẩn thì không thấy ở cả hai nơi.
    items = (await api.get("/scenarios")).json()
    assert len(items) == len(SCENARIOS) == 15 and [i["level"] for i in items] == ["A2"] * 5 + ["B1"] * 5 + ["B2"] * 5
    for item in items:
        source = SCENARIOS[item["id"]]
        assert item == {k: source[k] for k in ("id", "title_vi", "level", "goal")} | {
            "vocab_count": len(source["target_vocab"]), "milestone_count": len(source["milestones"])}, item
        detail = (await api.get(f"/scenarios/{item['id']}")).json()
        assert detail == {k: v for k, v in source.items() if k not in ("ai_facts", "common_error_types")}, detail
    await sql("UPDATE scenarios SET status = 'hidden' WHERE id = 'hotel_checkin'")
    assert "hotel_checkin" not in [i["id"] for i in (await api.get("/scenarios")).json()]
    failed(await api.get("/scenarios/hotel_checkin"), 404, "not_found")
    failed(await api.get("/scenarios/khong_co"), 404, "not_found")

    # 2. Bắt đầu phiên: phải đồng ý xử lý dữ liệu trước, tình huống phải đang hiển thị.
    me = learner | {"consent_at": None}
    failed(await start(), 403, "consent_required")
    me = learner
    failed(await start("hotel_checkin"), 404, "not_found")
    failed(await start("khong_co"), 404, "not_found")
    failed(await start(mode="la"), 422, "invalid_input")
    r = await start()
    assert r.status_code == 201, r.text
    session = r.json().pop("session_id")
    vocab = ["reservation", "menu", "recommend", "order", "bill"]
    assert r.json()["opening_line"].startswith("Good evening!") and r.json()["target_vocab"] == vocab
    assert r.json()["milestones"][0] == {"id": "m1", "description_vi": "Trả lời về việc đặt bàn"}

    # 3. Quản trị viên sửa tình huống và đổi prompt giữa chừng: phiên đang chạy giữ nội dung cũ (kiểm ở mục 4),
    #    máy chủ khởi động lại (nạp dữ liệu lần nữa) cũng không đè lên bản đã sửa.
    await sql("UPDATE scenarios SET ai_facts = 'moi', target_vocab = '{new}' WHERE id = 'restaurant_order'")
    await sql("UPDATE prompt_versions SET is_active = false")
    await sql("INSERT INTO prompt_versions (kind, version, content, is_active) VALUES "
              "('roleplay', 2, 'BAN 2 {ai_role}', true), ('analysis', 2, 'BAN 2', true)")
    async with app.state.pool.connection() as db:
        await seed(db)
    assert await sql("SELECT count(*) AS n, count(*) FILTER (WHERE ai_facts = 'moi') AS edited FROM scenarios") == [
        {"n": 15, "edited": 1}]
    assert await sql("SELECT version, is_active FROM prompt_versions ORDER BY version, kind") == [
        {"version": 1, "is_active": False}] * 2 + [{"version": 2, "is_active": True}] * 2

    # 4. Một lượt nói. Cả hai lời gọi LLM phải tới nơi trong lúc chưa cái nào trả lời, tức là chạy song song.
    turn1, reply1 = "Yes, I have reservation. My wife go with me.", "Great! What would you like to drink?"
    article, tense = error("reservation", "a reservation", False), error("go", "is coming", True)
    answers |= {"whisper": heard(turn1), "roleplay": f" {reply1}\n",
                "analysis": graded(turn1, [article, tense], used=["reservation", "menu"], milestones=["m1"])}
    gates |= {"roleplay": asyncio.Event(), "analysis": asyncio.Event()}
    first = asyncio.create_task(speak(session, 1))
    await until(lambda: len(calls) == 3)
    stats = app.state.pool.get_stats()
    assert stats["pool_available"] == stats["pool_size"], "trong lúc chờ AI không được giữ kết nối CSDL"
    #    Lượt đang xử lý: người khác gọi vào thì không thấy gì, còn ứng dụng gửi lại vì mất mạng thì chờ chung kết quả.
    me = other
    failed(await speak(session, 1), 404, "not_found")
    me = learner
    again = asyncio.create_task(speak(session, 1))
    await asyncio.sleep(0.1)  # cho lời gọi lại này tới nơi trước khi lượt xong
    gates.pop("roleplay").set()
    r = await first
    assert r.status_code == 201, r.text
    turn_id = r.json()["turn_id"]
    assert r.json() == {"turn_id": turn_id, "turn_no": 1, "transcript": turn1, "ai_reply": reply1}
    assert (await again).json() == r.json() and [who for who, _ in calls].count("whisper") == 1
    #    Có lời đáp rồi mà vẫn đang chấm: 202. Chấm xong: 200.
    r = await api.get(f"/turns/{turn_id}/feedback")
    assert r.status_code == 202, r.text
    gates.pop("analysis").set()
    r = await feedback(turn_id)
    shown = lambda e: {k: e[k] for k in ("span", "correction", "type", "explanation_vi")}
    feedback1 = {
        "status": "yellow", "praise_vi": "Bạn nói rõ ý.", "corrected": turn1,
        "errors": [shown(tense), shown(article)],  # lỗi làm sai nghĩa đứng trước
        "relevance": {"label": "relevant", "reason_vi": "Lý do."},
        "vocab": {"used": ["reservation"], "unused": ["menu", "recommend", "order", "bill"]},  # "menu" là LLM bịa
        "fluency": {"words_per_minute": 120, "long_pauses": 0},
        "milestones_reached": ["m1"],
    }
    assert (r.status_code, r.json()) == (200, feedback1), r.text

    # 5. CSDL và kho tệp có đủ những gì vừa trả về.
    row = (await sql("SELECT t.*, f.raw FROM turns t JOIN feedback f ON f.turn_id = t.id"))[0]
    assert row["transcript"] == turn1 and row["ai_reply"] == reply1 and row["words"] == heard(turn1)["words"]
    assert row["raw"] == answers["analysis"], "đầu ra thô phải giữ nguyên"
    assert row["audio_path"].startswith(f"{learner['id']}/")
    assert (conversation.AUDIO_DIR / row["audio_path"]).read_bytes() == b"am thanh"
    assert [e["span"] for e in await sql("SELECT span FROM errors ORDER BY position")] == ["go", "reservation"]
    assert await sql("SELECT word FROM vocab_usage") == [{"word": "reservation"}]

    #    Mỗi lời gọi LLM một dòng trong llm_calls. Tính tay chi phí: 600 token vào x 0,30 + 400 token đọc từ bộ đệm x 0,03
    #    + 200 token ra (cả phần suy nghĩ) x 2,50 = 692 USD cho một triệu lượt.
    rows = await sql("SELECT c.*, p.version, p.kind AS prompt_kind FROM llm_calls c "
                     "JOIN prompt_versions p ON p.id = c.prompt_version_id ORDER BY c.kind")
    assert [row["kind"] for row in rows] == ["roleplay", "analysis"]
    for row_ in rows:
        assert row_["turn_id"] == turn_id and row_["prompt_kind"] == row_["kind"] and row_["version"] == 1, row_
        assert (row_["model"], row_["attempt"], row_["status"]) == ("gemini-3.5-flash-lite", 1, "ok"), row_
        assert (row_["tokens_in"], row_["tokens_out"], float(row_["cost_usd"])) == (1000, 200, 0.000692), row_
        assert 50 <= row_["latency_ms"] < 3000, row_  # cổng ở mục 4 giữ mỗi lời gọi ít nhất 0,1 giây

    # 6. Gửi đi đúng thứ cần gửi: đủ tham số, đúng khóa ở tiêu đề (không ở đường dẫn), không lộ tên tệp của người học,
    #    dùng prompt và tình huống của lúc bắt đầu phiên.
    sent = dict(calls)
    whisper = sent["whisper"]
    assert whisper.headers["authorization"] == "Bearer khoa-groq"
    for part in (b"whisper-large-v3-turbo", b"verbose_json", b"\r\nword\r\n", b"\r\nsegment\r\n", b'"audio.m4a"', b"am thanh"):
        assert part in whisper.content, part
    assert b"ten rieng" not in whisper.content
    assert sent["roleplay"].headers["x-goog-api-key"] == "khoa-gemini" and "khoa" not in str(sent["roleplay"].url)
    assert sent["roleplay"].url.path.endswith("/gemini-3.5-flash-lite:generateContent")
    system = lambda request: json.loads(request.content)["systemInstruction"]["parts"][0]["text"]
    chat = lambda request: [(c["role"], c["parts"][0]["text"]) for c in json.loads(request.content)["contents"]]
    assert "You are Waiter" in system(sent["roleplay"]) and "grilled chicken with rice £12" in system(sent["roleplay"])
    assert "experienced English teacher" in system(sent["analysis"])
    assert f"<learner_turn>\n{turn1}\n</learner_turn>" in chat(sent["analysis"])[-1][1]

    # 7. Gửi lại lượt đã xong: nhận lại đúng lượt đó, không gọi AI lần nữa.
    calls.clear()
    r = await speak(session, 1, b"ban ghi khac")
    assert r.json() == {"turn_id": turn_id, "turn_no": 1, "transcript": turn1, "ai_reply": reply1} and not calls
    assert (conversation.AUDIO_DIR / row["audio_path"]).read_bytes() == b"am thanh"

    # 8. Lượt sau: AI biết các câu trước và mốc đã xong; phần phân tích biết câu AI vừa hỏi.
    turn2 = "I like football."
    answers |= {"whisper": heard(turn2), "roleplay": "Sorry, do you mean a drink?",
                "analysis": graded(turn2, label="off_topic")}
    r = await feedback((await speak(session, 2)).json()["turn_id"])
    assert r.json()["status"] == "yellow" and r.json()["errors"] == []  # không sai ngữ pháp nhưng lạc đề
    assert r.json()["vocab"] == {"used": [], "unused": ["menu", "recommend", "order", "bill"]}  # đã dùng ở lượt 1 thì thôi
    assert r.json()["fluency"] is None  # ba từ, quá ngắn để đo
    sent = dict(calls)
    said = lambda text: ("user", f"<learner_turn>\n{text}\n</learner_turn>")
    opening = "Good evening! Welcome to The Riverside. Do you have a reservation?"
    assert chat(sent["roleplay"]) == [("model", opening), said(turn1), ("model", reply1), said(turn2)]
    assert "[done] Trả lời về việc đặt bàn\n- [NEXT] Gọi đồ uống" in system(sent["roleplay"])
    assert f'AI line: "{reply1}"' in chat(sent["analysis"])[-1][1]

    turn3 = "Can I see the menu and the bill?"
    answers |= {"whisper": heard(turn3), "roleplay": "Of course.", "analysis": graded(turn3, used=["menu"])}
    for word in answers["whisper"]["words"][5:]:  # nói 5 từ, ngừng 2 giây rồi nói nốt 3 từ: 8 từ trong 6 giây
        word["start"], word["end"] = word["start"] + 2, word["end"] + 2
    r = await feedback((await speak(session, 3)).json()["turn_id"])
    assert r.json()["status"] == "green" and r.json()["vocab"]["unused"] == ["recommend", "order"]
    assert r.json()["fluency"] == {"words_per_minute": 80, "long_pauses": 1}  # chậm, ngừng dài mà vẫn chấm xanh
    assert (await feedback(turn_id)).json() == feedback1, "góp ý của lượt cũ không đổi theo lượt sau"

    # 9. Bản ghi không có lời nói: Whisper vẫn trả chữ, ba kiểu dưới đây đo được ngày 27/12/2026. Không gọi LLM, không lưu.
    async def turns() -> int:
        return (await sql("SELECT count(*) AS n FROM turns"))[0]["n"]

    before = await turns()
    calls.clear()
    for nothing in (heard("."), heard("Thank you.", 3, end=29.98), heard("you", 0.15, end=0.16)):
        answers["whisper"] = nothing
        failed(await speak(session, 4), 422, "no_speech")
    assert {who for who, _ in calls} == {"whisper"} and await turns() == before
    #    Còn "Thank you." nói thật thì phải nhận.
    answers["whisper"] = heard("Thank you.", 1.53, end=2)
    assert (await speak(session, 4)).status_code == 201

    # 10. Tệp không dùng được là lỗi của tệp; Whisper hỏng là lỗi của dịch vụ. Cả hai đều chưa lưu lượt nào.
    before = await turns()
    unreadable = {"error": {"message": "could not process file", "code": "invalid_media_file"}}
    for whisper, audio, name, status, code in (
        (None, b"x", "a.exe", 422, "invalid_audio"),
        (None, b"x" * (5 * 1024 * 1024 + 1), "a.wav", 422, "invalid_audio"),
        (httpx2.Response(400, json=unreadable), b"x", "a.wav", 422, "invalid_audio"),
        (heard("Too long.", 75, end=75), b"x", "a.webm", 422, "invalid_audio"),
        (httpx2.Response(401, json={"error": {"message": "Invalid API Key"}}), b"x", "a.wav", 503, "stt_unavailable"),
        (httpx2.ReadTimeout("treo"), b"x", "a.wav", 503, "stt_unavailable"),
    ):
        answers["whisper"] = whisper
        failed(await speak(session, 5, audio, name), status, code)
    failed(await speak(session, 0), 422, "invalid_input")
    failed(await speak(session, 40000), 422, "invalid_input")
    async with httpx2.AsyncClient() as app.state.http:  # thư viện HTTP thật tự chặn khóa sai dạng, chưa gửi gì đi
        for os.environ["GROQ_API_KEY"] in ("", "khoa-groq "):  # quên điền, dán thừa dấu cách: vẫn là 503, không phải 500
            failed(await speak(session, 5), 503, "stt_unavailable")
    app.state.http = fake_http
    assert await turns() == before and len(list(conversation.AUDIO_DIR.rglob("*.*"))) == before

    # 11. Nhập vai hỏng: báo 503 kèm mã lượt, câu nói vẫn được giữ. Gửi lại cũng báo như vậy, không giả vờ đã xong.
    turn5 = "I want the soup."
    for broken in (httpx2.Response(429, json={}), httpx2.ConnectTimeout("treo"), "  ",
                   httpx2.Response(200, json={"promptFeedback": {"blockReason": "SAFETY"}})):
        answers |= {"whisper": heard(turn5), "roleplay": broken, "analysis": graded(turn5)}
        no = await turns() + 1
        for _ in range(2):
            r = await speak(session, no)
            failed(r, 503, "llm_unavailable")
        #   Một lần gọi, hai lần thử lại rồi thôi. Gửi lại bằng cùng turn_no thì không gọi thêm: việc đó của /retry.
        status = "timeout" if isinstance(broken, httpx2.TimeoutException) else "error"
        assert await tried(r.json()["turn_id"], "roleplay") == [(1, status), (2, status), (3, status)]
        saved = await sql("SELECT * FROM turns WHERE id = %s", r.json()["turn_id"])
        assert saved[0]["transcript"] == turn5 and saved[0]["ai_reply"] is None
        assert (await feedback(r.json()["turn_id"])).status_code == 200  # phần chấm vẫn chạy được

    # 12. Phân tích hỏng: vẫn có lời đáp, góp ý báo 503, không có dòng feedback nào được tạo.
    turn6 = "Can I have the bill?"
    answers |= {"whisper": heard(turn6), "roleplay": "Sure."}
    before = await sql("SELECT count(*) AS n FROM feedback")
    for broken in (httpx2.ReadTimeout("treo"), "khong phai json", {"grammar": {}}, graded(turn6, [error("bills", "bill", False)]),
                   graded(turn6, milestones=["m9"])):
        answers["analysis"] = broken
        r = await speak(session, await turns() + 1)
        assert r.status_code == 201, r.text
        failed(await feedback(r.json()["turn_id"]), 503, "llm_unavailable")
        status = "timeout" if isinstance(broken, httpx2.TimeoutException) else "invalid_json"
        assert await tried(r.json()["turn_id"], "analysis") == [(1, status), (2, status), (3, status)]
    #     Chấm được nhưng CSDL không nhận: cũng vậy.
    answers["analysis"] = graded(turn6)
    await sql("ALTER TABLE feedback ADD CONSTRAINT thu CHECK (corrected <> 'Can I have the bill?') NOT VALID")
    r = await speak(session, await turns() + 1)
    failed(await feedback(r.json()["turn_id"]), 503, "llm_unavailable")
    await sql("ALTER TABLE feedback DROP CONSTRAINT thu")
    assert await sql("SELECT count(*) AS n FROM feedback") == before

    # 13. Hỏng một hai lần đầu thì lần sau cứu được, người học không biết gì. Lần nào cũng ghi vào llm_calls.
    turn7 = "The soup was cold."
    html = httpx2.Response(200, text="<html>")  # báo thành công mà không phải JSON
    answers |= {"whisper": heard(turn7), "roleplay": [html, httpx2.ReadTimeout("treo"), "Oh, I am sorry."],
                "analysis": ["khong phai json", graded(turn7, milestones=["m9"]), graded(turn7)]}
    r = await speak(session, await turns() + 1)
    assert (r.status_code, r.json()["ai_reply"]) == (201, "Oh, I am sorry."), r.text
    saved = r.json()["turn_id"]
    assert (await feedback(saved)).status_code == 200
    assert await tried(saved, "roleplay") == [(1, "error"), (2, "timeout"), (3, "ok")]
    assert await tried(saved, "analysis") == [(1, "invalid_json"), (2, "invalid_json"), (3, "ok")]
    #     JSON sai vẫn tốn tiền nên vẫn ghi token; không nhận được gì thì ghi 0.
    rows = await sql("SELECT status, tokens_in > 0 AS paid, cost_usd > 0 AS cost FROM llm_calls WHERE turn_id = %s", saved)
    assert all(row_["paid"] == row_["cost"] == (row_["status"] in ("ok", "invalid_json")) for row_ in rows), rows

    # 14. AI treo: mỗi lời gọi có hạn, cả lượt cũng có hạn, nên thử lại không bao giờ kéo dài hơn lúc ứng dụng còn chờ.
    async def hang(who: str) -> tuple[httpx2.Response, float]:
        gates[who] = asyncio.Event()
        started = time.monotonic()
        r = await speak(session, await turns() + 1)
        return r, time.monotonic() - started

    answers |= {"whisper": heard(turn7), "roleplay": "Sure.", "analysis": graded(turn7)}
    fake_http.timeout, llm.MIN_SECONDS = 0.1, 0.1
    r, seconds = await hang("roleplay")
    failed(r, 503, "llm_unavailable")
    assert await tried(r.json()["turn_id"], "roleplay") == [(1, "timeout"), (2, "timeout"), (3, "timeout")]
    assert 0.3 <= seconds < 0.6, seconds
    #     Hết giờ của lượt thì thôi, dù chưa đủ ba lần: lần gọi cuối bị cắt ngắn, còn quá ít giờ thì không gọi nữa.
    fake_http.timeout, conversation.TURN_SECONDS = 0.4, 0.6
    for llm.MIN_SECONDS, times, total in ((0.1, 2, 0.6), (0.3, 1, 0.4)):
        r, seconds = await hang("roleplay")
        failed(r, 503, "llm_unavailable")
        assert len(await tried(r.json()["turn_id"], "roleplay")) == times
        assert total - 0.05 <= seconds < total + 0.15, seconds
    del gates["roleplay"]
    #     Whisper treo cũng có hạn, vì nó ăn vào giờ của cả lượt.
    r, seconds = await hang("whisper")
    failed(r, 503, "stt_unavailable")
    assert seconds < 0.55, seconds
    del gates["whisper"]
    fake_http.timeout, llm.MIN_SECONDS, conversation.TURN_SECONDS = 12, 2, 28

    # 15. Không ghi được llm_calls thì người học vẫn có lời đáp và góp ý.
    await sql("ALTER TABLE llm_calls ADD CONSTRAINT thu CHECK (attempt > 9) NOT VALID")
    r = await speak(session, await turns() + 1)
    assert r.status_code == 201 and (await feedback(r.json()["turn_id"])).status_code == 200
    await sql("ALTER TABLE llm_calls DROP CONSTRAINT thu")

    # 16. Gửi lại một lượt hỏng bằng /retry: chỉ gọi phần còn thiếu, không nhận dạng lại, không tạo lượt mới.
    down = httpx2.Response(503, json={})
    asked = lambda: sorted(who for who, _ in calls)

    async def broken_turn(roleplay, analysis) -> dict:
        answers.update({"whisper": heard(turn7), "roleplay": roleplay, "analysis": analysis})
        no = await turns() + 1
        r = await speak(session, no)
        await feedback(r.json()["turn_id"])  # chờ chấm xong
        answers.update({"roleplay": "Sure.", "analysis": graded(turn7)})
        calls.clear()
        return {"turn_id": r.json()["turn_id"], "turn_no": no, "transcript": turn7, "ai_reply": "Sure."}

    whole = await broken_turn(down, down)  # thiếu cả hai
    before = await turns()
    r = await retry(whole["turn_id"])
    assert (r.status_code, r.json()) == (200, whole), r.text
    assert (await feedback(whole["turn_id"])).json()["status"] == "green"
    assert asked() == ["analysis", "roleplay"] and await turns() == before
    assert (await tried(whole["turn_id"], "roleplay"))[-1] == (1, "ok")  # gửi lại thì đếm lại từ 1
    calls.clear()
    assert (await retry(whole["turn_id"])).json() == whole and not calls  # đủ rồi thì không gọi gì

    turn = await broken_turn(down, graded(turn7))  # chỉ thiếu lời đáp
    assert (await retry(turn["turn_id"])).json() == turn and asked() == ["roleplay"]

    turn = await broken_turn("Sure.", down)  # chỉ thiếu góp ý: trả lời ngay, ứng dụng hỏi góp ý như thường
    gates["analysis"] = asyncio.Event()
    assert (await retry(turn["turn_id"])).json() == turn
    assert (await api.get(f"/turns/{turn['turn_id']}/feedback")).status_code == 202
    assert (await retry(turn["turn_id"])).json() == turn and asked() == ["analysis"]  # đang chấm thì không chấm thêm lần nữa
    gates.pop("analysis").set()
    assert (await feedback(turn["turn_id"])).status_code == 200

    turn = await broken_turn(down, down)  # bấm hai lần liền: chờ chung một kết quả
    both = await asyncio.gather(retry(turn["turn_id"]), retry(turn["turn_id"]))
    assert [r.json() for r in both] == [turn, turn] and (await feedback(turn["turn_id"])).status_code == 200
    assert asked() == ["analysis", "roleplay"]

    turn = await broken_turn(down, down)  # vẫn hỏng: vẫn báo lỗi kèm mã lượt, không có góp ý giả
    answers |= {"roleplay": down, "analysis": down}
    r = await retry(turn["turn_id"])
    assert failed(r, 503, "llm_unavailable") and r.json()["turn_id"] == turn["turn_id"]
    assert r.json()["transcript"], "ứng dụng cần câu đã nhận dạng để hiện lại cho người học"
    failed(await feedback(turn["turn_id"]), 503, "llm_unavailable")
    #     Người học nói câu khác rồi mới gửi lại: AI trả lời theo hội thoại tới đúng lượt đó, không thấy câu nói sau.
    answers |= {"whisper": heard("Never mind."), "roleplay": "OK.", "analysis": graded("Never mind.")}
    await feedback((await speak(session, turn["turn_no"] + 1)).json()["turn_id"])
    calls.clear()
    answers["analysis"] = graded(turn7)
    assert (await retry(turn["turn_id"])).json() == turn | {"ai_reply": "OK."}
    await feedback(turn["turn_id"])
    sent = dict(calls)
    assert chat(sent["roleplay"])[-1] == said(turn7) and "Never mind." not in str(chat(sent["roleplay"]))
    assert "You are Waiter" in system(sent["roleplay"])  # prompt và tình huống vẫn của lúc bắt đầu phiên

    # 17. Dữ liệu của người khác thì như không tồn tại; phiên đã kết thúc thì không nhận thêm lượt.
    me = other
    failed(await api.get(f"/turns/{turn_id}/feedback"), 404, "not_found")
    failed(await speak(session, 1), 404, "not_found")
    calls.clear()
    failed(await retry(turn_id), 404, "not_found")
    me = learner
    failed(await retry(999999), 404, "not_found")
    await sql("UPDATE sessions SET ended_at = now(), summary = '{}' WHERE id = %s", session)
    failed(await speak(session, 99), 409, "session_ended")
    failed(await retry(turn_id), 409, "session_ended")
    assert not calls

    # 18. Phiên mới dùng tình huống và prompt mới nhất.
    session = (await start()).json()["session_id"]
    calls.clear()
    answers |= {"whisper": heard(turn6), "roleplay": "Sure.", "analysis": graded(turn6)}
    await feedback((await speak(session, 1)).json()["turn_id"])
    assert system(dict(calls)["roleplay"]) == "BAN 2 Waiter" and system(dict(calls)["analysis"]) == "BAN 2"

    # 19. Tổng kết một phiên mô phỏng: năm lượt, trong đó lượt 3 không chấm được, lượt 5 còn đang xử lý khi bấm Kết thúc.
    await sql("UPDATE scenarios SET target_vocab = %s WHERE id = 'restaurant_order'", vocab)
    r = await start(mode="simulation")
    session = r.json()["session_id"]
    tense, article = error("go", "is coming", True, "tense"), error("reservation", "a reservation", False, "article")

    async def say(no: int, whisper: dict, analysis) -> httpx2.Response:
        answers.update({"whisper": whisper, "roleplay": "Sure.", "analysis": analysis})
        return await speak(session, no)

    fixed1 = "Yes, I have a reservation. My wife is coming with me."
    analysis1 = graded(turn1, [article, tense], milestones=["m2"])
    analysis1["grammar"]["corrected"] = fixed1
    slow = heard(turn3)
    for word in slow["words"][5:]:  # như lượt 3 ở mục 8: 80 từ/phút, một lần ngừng dài
        word["start"], word["end"] = word["start"] + 2, word["end"] + 2
    for no, whisper, analysis in ((1, heard(turn1), analysis1), (2, heard(turn2), graded(turn2, label="off_topic")),
                                  (3, heard(turn6), down), (4, heard("I like football too."), graded("I like football too."))):
        await feedback((await say(no, whisper, analysis)).json()["turn_id"])
    failed(await api.get(f"/sessions/{session}"), 404, "not_found")  # chưa kết thúc thì chưa có tổng kết
    gates |= {"roleplay": asyncio.Event(), "analysis": asyncio.Event()}
    calls.clear()
    last = asyncio.create_task(say(5, slow, graded(turn3, [error("see", "to see", False, "tense")], "partially_relevant",
                                                   milestones=["m1", "m2"])))
    await until(lambda: len(calls) == 3)
    ends = [asyncio.create_task(api.post(f"/sessions/{session}/end")) for _ in range(2)]  # bấm hai lần liền
    await asyncio.sleep(0.05)
    gates.pop("roleplay").set()
    assert (await last).status_code == 201
    await asyncio.sleep(0.05)
    assert not any(job.done() for job in ends), "phải chờ lượt cuối chấm xong"
    gates.pop("analysis").set()
    r, again = [await job for job in ends]
    assert r.status_code == 200 and again.json() == r.json(), r.text
    done = r.json()
    #     Tính tay trên bốn lượt chấm được (1, 2, 4, 5):
    #     ngữ pháp  2, 0, 0, 1 lỗi              -> (50 + 100 + 100 + 75) / 4 = 81,25 -> 81
    #     phù hợp   đúng, lạc đề, đúng, một phần -> (100 + 0 + 100 + 50) / 4  = 62,5  -> 63
    #     từ vựng   reservation, menu, bill trên 5 từ mục tiêu                -> 60
    #     trôi chảy lượt 1: 120 từ/phút -> 100; lượt 5: 80 - 10 (một lần ngừng) = 70; lượt 2, 4 quá ngắn -> 85
    #     trung bình (81 + 63 + 60 + 85) / 4 = 72,25 -> 72
    assert done["scores"] == {"overall": 72, "grammar": 81, "relevance": 63, "vocab": 60, "fluency": 85}, done["scores"]
    assert done["top_errors"] == [{"type": "tense", "count": 2, "example": "go → is coming"},
                                  {"type": "article", "count": 1, "example": "reservation → a reservation"}]
    assert done["milestones_completed"] == ["m1", "m2"]
    assert done["sentences_to_retry"] == [{"original": turn1, "suggested": fixed1}, {"original": turn3, "suggested": turn3}]
    #     Đủ năm lượt đã nói; góp ý giống hệt khi hỏi từng lượt; lượt không chấm được thì để trống.
    assert [(t["turn_no"], t["feedback"] is None) for t in done["turns"]] == [(1, False), (2, False), (3, True), (4, False), (5, False)]
    for t in done["turns"]:
        r = await feedback(t["turn_id"])
        assert r.json() == t["feedback"] if t["feedback"] else r.status_code == 503
    assert done["mode"] == "simulation" and done["scenario"]["target_vocab"] == vocab and "ai_facts" not in done["scenario"]

    #     Mở lại từ lịch sử: vẫn vậy, kể cả khi tình huống đã sửa. Hôm nay được tính một ngày học.
    await sql("UPDATE scenarios SET title_vi = 'Tên mới', target_vocab = '{new}' WHERE id = 'restaurant_order'")
    assert (await api.get(f"/sessions/{session}")).json() == done
    newest = (await api.get("/sessions")).json()[0]
    assert newest == {"session_id": session, "title_vi": done["scenario"]["title_vi"], "mode": "simulation",
                      "ended_at": done["ended_at"], "score": 72}, newest
    assert await sql("SELECT count(*) AS n FROM study_days WHERE user_id = %s", learner["id"]) == [{"n": 1}]
    failed(await speak(session, 6), 409, "session_ended")
    #     Người khác không xem, không kết thúc hộ được.
    me = other
    assert (await api.get("/sessions")).json() == []
    failed(await api.get(f"/sessions/{session}"), 404, "not_found")
    failed(await api.post(f"/sessions/{session}/end"), 404, "not_found")
    me = learner

    #     Mạng chậm, câu cuối tới máy chủ sau lúc bấm Kết thúc: câu tới trong lúc còn chờ chấm thì vẫn vào tổng kết.
    session = (await start()).json()["session_id"]
    gates["analysis"] = asyncio.Event()
    assert (await say(1, heard(turn6), graded(turn6))).status_code == 201
    end = asyncio.create_task(api.post(f"/sessions/{session}/end"))
    await asyncio.sleep(0.05)
    gates["whisper"] = asyncio.Event()
    calls.clear()
    late = asyncio.create_task(speak(session, 2))
    await until(lambda: calls)
    gates.pop("analysis").set()
    await asyncio.sleep(0.05)
    gates.pop("whisper").set()
    assert (await late).status_code == 201
    done = (await end).json()
    assert [(t["turn_no"], t["feedback"] is None) for t in done["turns"]] == [(1, False), (2, False)], done["turns"]
    assert (await api.get(f"/sessions/{session}")).json() == done

    #     Phiên kết thúc trong lúc câu còn đang nhận dạng: từ chối, không lưu thêm câu nào vào phiên đã có tổng kết.
    session = (await start()).json()["session_id"]
    await feedback((await say(1, heard(turn6), graded(turn6))).json()["turn_id"])
    gates["whisper"] = asyncio.Event()
    calls.clear()
    late = asyncio.create_task(speak(session, 2))
    await until(lambda: calls)
    await sql("UPDATE sessions SET ended_at = now(), summary = '{}' WHERE id = %s", session)
    gates.pop("whisper").set()
    failed(await late, 409, "session_ended")
    assert await sql("SELECT count(*) AS n FROM turns WHERE session_id = %s", session) == [{"n": 1}]
    await sql("DELETE FROM sessions WHERE id = %s", session)

    #     Không lượt nào chấm được thì không có điểm nào, không phải 0 điểm.
    session = (await start()).json()["session_id"]
    await feedback((await say(1, heard(turn6), down)).json()["turn_id"])
    done = (await api.post(f"/sessions/{session}/end")).json()
    assert set(done["scores"].values()) == {None} and done["top_errors"] == done["sentences_to_retry"] == [], done
    assert len(done["turns"]) == 1 and (await api.get("/sessions")).json()[0]["score"] is None
    #     Chưa nói câu nào: không có tổng kết, phiên bị xóa.
    session = (await start()).json()["session_id"]
    r = await api.post(f"/sessions/{session}/end")
    assert (r.status_code, r.content) == (204, b""), r.text
    assert await sql("SELECT id FROM sessions WHERE id = %s", session) == []
    failed(await api.post(f"/sessions/{session}/end"), 404, "not_found")

    # 20. Log có nguyên nhân lỗi nhưng không có câu nói của người học và không có khóa API.
    text = log.getvalue()
    for reason in ("Invalid API Key", "ReadTimeout", "LocalProtocolError", "HTTP 429", "JSON sai schema", "CheckViolation"):
        assert reason in text, reason
    for secret in (turn1, turn2, turn5, turn6, turn7, "bills", "khoa-"):
        assert secret not in text, secret


async def run() -> None:
    global fake_http
    async with app.router.lifespan_context(app), httpx2.AsyncClient(transport=httpx2.MockTransport(fake_ai)) as fake_http:
        app.state.http = fake_http
        await main()


asyncio.run(run())
print("test_conversation OK")
