"""PB-26: kiểm tra một lượt nói, từ gửi tệp ghi âm tới lấy góp ý. Chạy khi `docker compose up` đang bật:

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
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import httpx2
import psycopg

URL = os.environ["DATABASE_URL"]
TEST_URL = URL.rsplit("/", 1)[0] + "/weesay_test"
os.environ |= {"DATABASE_URL": TEST_URL, "GROQ_API_KEY": "khoa-groq", "GEMINI_API_KEY": "khoa-gemini",
               "GEMINI_MODEL": "gemini-thu"}
os.environ.pop("DEV_USER_EMAIL", None)

from app import conversation
from app.auth import current_user
from app.db import SCHEMA
from app.main import app
from app.seed import seed

with psycopg.connect(URL, autocommit=True) as conn:
    conn.execute("DROP DATABASE IF EXISTS weesay_test WITH (FORCE)")
    conn.execute("CREATE DATABASE weesay_test")
with psycopg.connect(TEST_URL) as conn:
    conn.execute(SCHEMA.read_text("utf-8"))
conversation.AUDIO_DIR = Path(tempfile.mkdtemp())
log = io.StringIO()
logging.getLogger("uvicorn.error").addHandler(logging.StreamHandler(log))

# ===== Whisper và Gemini giả =====
answers = {}  # câu trả lời sắp tới của "whisper", "roleplay", "analysis": dữ liệu, httpx2.Response hoặc ngoại lệ
calls = []  # các lời gọi đã nhận: (tên dịch vụ, httpx2.Request)
gates = {}  # tên dịch vụ -> asyncio.Event: dịch vụ chờ mở cổng rồi mới trả lời


async def fake_ai(request: httpx2.Request) -> httpx2.Response:
    if request.url.host == "api.groq.com":
        who = "whisper"
    else:
        who = "analysis" if "responseJsonSchema" in json.loads(request.content)["generationConfig"] else "roleplay"
    calls.append((who, request))
    if who in gates:
        await gates[who].wait()
    answer = answers[who]
    if isinstance(answer, Exception):
        raise answer
    if isinstance(answer, httpx2.Response):
        return answer
    if who == "whisper":
        return httpx2.Response(200, json=answer)
    text = answer if isinstance(answer, str) else json.dumps(answer, ensure_ascii=False)
    return httpx2.Response(200, json={"candidates": [{"content": {"parts": [{"text": text}]}}]})


def heard(text: str, duration: float = 3, end: float = 3) -> dict:
    """Thứ Whisper trả về. end là lúc đoạn cuối kết thúc."""
    words = [{"word": w, "start": i / 10, "end": i / 10 + 0.1} for i, w in enumerate(text.split())]
    return {"text": " " + text, "duration": duration, "words": words, "segments": [{"start": 0, "end": end, "text": text}]}


def graded(turn: str, errors=(), label="relevant", used=(), milestones=()) -> dict:
    """Thứ LLM phân tích trả về."""
    return {"grammar": {"errors": list(errors), "corrected": turn}, "relevance": {"label": label, "reason_vi": "Lý do."},
            "vocab": {"used": list(used)}, "milestones_reached": list(milestones), "praise_vi": "Bạn nói rõ ý."}


def error(span: str, correction: str, affects_meaning: bool) -> dict:
    return {"span": span, "correction": correction, "type": "other", "needs_context": False,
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
    learner, other = [(await sql("INSERT INTO users (full_name, email, password_hash, consent_at) VALUES "
                                 "('Người học', %s, 'x', now()) RETURNING id, consent_at", email))[0]
                      for email in ("mot@example.com", "hai@example.com")]

    # 1. Chưa có đăng nhập và không đặt DEV_USER_EMAIL thì không ai vào được. Đặt rồi thì chỉ có một người học thử.
    for r in (await start(), await speak(1, 1), await api.get("/turns/1/feedback")):
        failed(r, 401, "unauthorized")
    os.environ["DEV_USER_EMAIL"] = "dev@example.com"
    assert [(await start()).status_code for _ in range(2)] == [201, 201]
    assert len(await sql("SELECT id FROM users WHERE email = 'dev@example.com'")) == 1
    app.dependency_overrides[current_user] = lambda: me  # từ đây bài kiểm tra tự chọn người gọi
    me = learner

    # 2. Bắt đầu phiên: phải đồng ý xử lý dữ liệu trước, tình huống phải đang hiển thị.
    me = learner | {"consent_at": None}
    failed(await start(), 403, "consent_required")
    me = learner
    await sql("UPDATE scenarios SET status = 'hidden' WHERE id = 'hotel_checkin'")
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
        "fluency": None,  # PB-28 mới tính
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

    # 6. Gửi đi đúng thứ cần gửi: đủ tham số, đúng khóa ở tiêu đề (không ở đường dẫn), không lộ tên tệp của người học,
    #    dùng prompt và tình huống của lúc bắt đầu phiên.
    sent = dict(calls)
    whisper = sent["whisper"]
    assert whisper.headers["authorization"] == "Bearer khoa-groq"
    for part in (b"whisper-large-v3-turbo", b"verbose_json", b"\r\nword\r\n", b"\r\nsegment\r\n", b'"audio.m4a"', b"am thanh"):
        assert part in whisper.content, part
    assert b"ten rieng" not in whisper.content
    assert sent["roleplay"].headers["x-goog-api-key"] == "khoa-gemini" and "khoa" not in str(sent["roleplay"].url)
    assert sent["roleplay"].url.path.endswith("/gemini-thu:generateContent")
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
    sent = dict(calls)
    said = lambda text: ("user", f"<learner_turn>\n{text}\n</learner_turn>")
    opening = "Good evening! Welcome to The Riverside. Do you have a reservation?"
    assert chat(sent["roleplay"]) == [("model", opening), said(turn1), ("model", reply1), said(turn2)]
    assert "[done] Trả lời về việc đặt bàn\n- [NEXT] Gọi đồ uống" in system(sent["roleplay"])
    assert f'AI line: "{reply1}"' in chat(sent["analysis"])[-1][1]

    turn3 = "Can I see the menu and the bill?"
    answers |= {"whisper": heard(turn3), "roleplay": "Of course.", "analysis": graded(turn3, used=["menu"])}
    r = await feedback((await speak(session, 3)).json()["turn_id"])
    assert r.json()["status"] == "green" and r.json()["vocab"]["unused"] == ["recommend", "order"]
    assert (await feedback(turn_id)).json() == feedback1, "góp ý của lượt cũ không đổi theo lượt sau"
    await sql("UPDATE turns SET words_per_minute = 96 WHERE id = %s", turn_id)
    assert (await feedback(turn_id)).json()["fluency"] == {"words_per_minute": 96, "long_pauses": 0}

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
    #     Chấm được nhưng CSDL không nhận: cũng vậy.
    answers["analysis"] = graded(turn6)
    await sql("ALTER TABLE feedback ADD CONSTRAINT thu CHECK (corrected <> 'Can I have the bill?') NOT VALID")
    r = await speak(session, await turns() + 1)
    failed(await feedback(r.json()["turn_id"]), 503, "llm_unavailable")
    await sql("ALTER TABLE feedback DROP CONSTRAINT thu")
    assert await sql("SELECT count(*) AS n FROM feedback") == before

    # 13. Dữ liệu của người khác thì như không tồn tại; phiên đã kết thúc thì không nhận thêm lượt.
    me = other
    failed(await api.get(f"/turns/{turn_id}/feedback"), 404, "not_found")
    failed(await speak(session, 1), 404, "not_found")
    me = learner
    await sql("UPDATE sessions SET ended_at = now(), summary = '{}' WHERE id = %s", session)
    failed(await speak(session, 99), 409, "session_ended")

    # 14. Phiên mới dùng tình huống và prompt mới nhất.
    session = (await start()).json()["session_id"]
    calls.clear()
    answers |= {"whisper": heard(turn6), "roleplay": "Sure.", "analysis": graded(turn6)}
    await feedback((await speak(session, 1)).json()["turn_id"])
    assert system(dict(calls)["roleplay"]) == "BAN 2 Waiter" and system(dict(calls)["analysis"]) == "BAN 2"

    # 15. Log có nguyên nhân lỗi nhưng không có câu nói của người học và không có khóa API.
    text = log.getvalue()
    for reason in ("Invalid API Key", "ReadTimeout", "LocalProtocolError", "HTTP 429", "JSON sai schema", "CheckViolation"):
        assert reason in text, reason
    for secret in (turn1, turn2, turn5, turn6, "bills", "khoa-"):
        assert secret not in text, secret


async def run() -> None:
    global fake_http
    async with app.router.lifespan_context(app), httpx2.AsyncClient(transport=httpx2.MockTransport(fake_ai)) as fake_http:
        app.state.http = fake_http
        await main()


asyncio.run(run())
print("test_conversation OK")
