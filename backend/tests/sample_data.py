"""Dữ liệu mẫu cho web quản trị: người học, phiên luyện, lượt nói và lời gọi AI với số liệu biết trước.

    docker compose exec backend python tests/sample_data.py         # nạp vào CSDL dev, nạp lại thì thay bản cũ
    docker compose exec backend python tests/sample_data.py --xoa   # gỡ ra

Người mẫu có settings = {"mau": true}, nên gỡ ra không đụng tới tài khoản thật. test_admin.py dùng lại tệp này: các con số
trong bài kiểm tra tính tay từ đây, sửa ở đây thì phải tính lại.
"""
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import psycopg
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb

from app.account import hasher

PASSWORD = "matkhau-mau"
PER_DAY = [3, 0, 2, 4, 1, 5, 0, 2, 3, 1, 4, 2, 0, 3]  # số phiên mỗi ngày trong 14 ngày, cuối là hôm nay
DAYS_AGO = [13 - i for i, n in enumerate(PER_DAY) for _ in range(n)] + [20] * 10 + [40]

# (loại lỗi, đoạn sai, đoạn sửa). Lượt thứ k dưới 30 có lỗi đầu, dưới 20 thêm lỗi thứ hai, dưới 10 đủ ba.
SAID = "Yesterday I go to airport and arrive to hotel."
MISTAKES = [("article", "airport", "the airport"), ("tense", "go", "went"), ("preposition", "arrive to", "arrive at")]
OLD_MISTAKE = ("plural", "two ticket", "two tickets")


def clear(conn: psycopg.Connection) -> None:
    conn.execute("DELETE FROM llm_calls WHERE turn_id IN (SELECT t.id FROM turns t JOIN sessions s ON s.id = t.session_id "
                 "JOIN users u ON u.id = s.user_id WHERE u.settings ? 'mau')")
    conn.execute("DELETE FROM users WHERE settings ? 'mau'")


def fill(conn: psycopg.Connection) -> None:
    clear(conn)
    db = conn.cursor(row_factory=dict_row)
    users, password_hash = [], hasher.hash(PASSWORD)
    for n in range(1, 33):
        phone, google = 25 <= n <= 28, n >= 29
        db.execute("INSERT INTO users (full_name, email, phone, google_sub, password_hash, is_locked, age_confirmed_at, consent_at, "
                   "survey_done_at, level, goal, field, minutes_per_day, settings, last_active_at) VALUES "
                   "(%s, %s, %s, %s, %s, %s, now(), now(), now(), %s, %s, 'Kế toán', 15, '{\"mau\": true}', "
                   "now() - make_interval(hours => %s)) RETURNING id",
                   ["Đặng Ánh Mẫu" if n == 7 else f"Người mẫu {n:02}", None if phone else f"mau{n:02}@example.com",
                    f"+849000000{n}" if phone else None, f"mau-{n}" if google else None, None if google else password_hash,
                    n in (5, 17), "A2" if n <= 12 else "B1" if n <= 24 else "B2", ("travel", "interview", "work")[n % 3], n])
        users.append(db.fetchone()["id"])

    scenarios = [r["id"] for r in db.execute("SELECT id FROM scenarios ORDER BY id").fetchall()]
    turns = []
    for i, days in enumerate(DAYS_AGO):
        session = add_session(db, users[i % 32], scenarios[i % len(scenarios)], "practice" if i < 26 else "simulation", days)
        for turn_no in range(1, 4 if i < 20 else 3 if i < 40 else 2):
            turns.append(add_turn(db, session, turn_no, len(turns)))
        if i < 30:
            db.execute("UPDATE sessions SET ended_at = started_at + interval '10 minutes', score_grammar = 80, score_relevance = 90, "
                       "score_vocab = 70, score_fluency = 60, summary = %s WHERE id = %s",
                       [Jsonb({"top_errors": [], "milestones_completed": [], "sentences_to_retry": []}), session])
    add_session(db, users[0], scenarios[0], "practice", 1)  # mở ra rồi thoát, chưa nói câu nào

    # Lời gọi thứ i của mỗi mô hình có độ trễ 20 × i mili giây. Số lẻ là nhập vai, số chẵn là phân tích.
    for model, count, roleplay, analysis, broken in (
        ("gemini-3.5-flash-lite", 100, 0.0003, 0.0009, {3: "timeout", 2: "error", 4: "error"}),
        ("gpt-6-luna", 60, 0.0001, 0.0004, {2: "invalid_json"}),
        ("claude-haiku-5-5", 40, None, 0.0005, {}),  # mô hình này chỉ có lời gọi phân tích
    ):
        for i in range(1, count + 1):
            kind = "roleplay" if i % 2 and roleplay else "analysis"
            status = broken.get(i, "ok")
            answered = status in ("ok", "invalid_json")  # JSON hỏng thì mô hình vẫn đã trả lời nên vẫn mất tiền
            add_call(db, turns[(i - 1) % 100], kind, model, status, 20 * i,
                     (roleplay if kind == "roleplay" else analysis) if answered else 0, i)
    for i in range(5):
        add_call(db, turns[100], "analysis", "gemini-3.5-flash-lite", "ok", 1000, 1, 40 * 24 * 60 + i)


def add_session(db: psycopg.Cursor, user_id: int, scenario_id: str, mode: str, days_ago: int) -> int:
    """Phiên bắt đầu lúc 00:05 giờ Việt Nam, tức 17:05 hôm trước theo giờ UTC: tính nhầm múi giờ là lệch ngày."""
    return db.execute("""
        INSERT INTO sessions (user_id, scenario_id, scenario_snapshot, mode, roleplay_prompt_id, analysis_prompt_id, started_at)
        SELECT %s, s.id, to_jsonb(s), %s::practice_mode, (SELECT id FROM prompt_versions WHERE kind = 'roleplay' AND is_active),
               (SELECT id FROM prompt_versions WHERE kind = 'analysis' AND is_active),
               ((now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date - %s + time '00:05') AT TIME ZONE 'Asia/Ho_Chi_Minh'
        FROM scenarios s WHERE s.id = %s RETURNING id""", [user_id, mode, days_ago, scenario_id]).fetchone()["id"]


def add_turn(db: psycopg.Cursor, session_id: int, turn_no: int, k: int) -> int:
    """Lượt thứ k tính từ đầu bộ mẫu. k 97 tới 99 là lượt AI hỏng nên chưa chấm được, k 100 là lượt cũ 40 ngày."""
    mistakes = [OLD_MISTAKE] if k == 100 else [m for m, limit in zip(MISTAKES, (30, 20, 10)) if k < limit]
    said = "I need two ticket, please." if k == 100 else SAID if mistakes else "Could I have the menu, please?"
    turn_id = db.execute(
        "INSERT INTO turns (session_id, turn_no, audio_path, transcript, words, words_per_minute, long_pauses, ai_reply, created_at) "
        "SELECT id, %s, user_id || '/' || id || %s, %s, '[]', %s, %s, 'Of course. Anything else?', "
        "started_at + make_interval(mins => %s) FROM sessions WHERE id = %s RETURNING id",
        [turn_no, f"-{turn_no}.m4a", said, None if k % 10 == 9 else 110, k % 3, turn_no, session_id]).fetchone()["id"]
    if 97 <= k < 100:
        return turn_id
    corrected = said
    for _, span, correction in mistakes:
        corrected = corrected.replace(span, correction)
    label = "partially_relevant" if k % 25 == 24 else "relevant"
    errors = [{"span": span, "correction": correction, "type": kind, "explanation_vi": "Giải thích mẫu.",
               "affects_meaning": kind == "tense", "needs_context": False} for kind, span, correction in mistakes]
    raw = {"grammar": {"errors": errors, "corrected": corrected}, "relevance": {"label": label, "reason_vi": "Lý do mẫu."},
           "vocab": {"used": []}, "milestones_reached": ["m1"], "praise_vi": "Bạn nói rõ ý."}
    db.execute("INSERT INTO feedback (turn_id, praise_vi, corrected, relevance, relevance_reason_vi, milestones_reached, raw) "
               "VALUES (%s, %s, %s, %s, %s, %s, %s)",
               [turn_id, raw["praise_vi"], corrected, label, "Lý do mẫu.", ["m1"], Jsonb(raw)])
    for position, e in enumerate(errors, 1):
        db.execute("INSERT INTO errors VALUES (%s, %s, %s, %s, %s, %s, %s, %s)",
                   [turn_id, position, e["type"], e["span"], e["correction"], e["explanation_vi"], e["affects_meaning"], False])
    return turn_id


def add_call(db: psycopg.Cursor, turn_id: int, kind: str, model: str, status: str, latency_ms: int, cost: float, minutes_ago: int) -> None:
    db.execute("INSERT INTO llm_calls (turn_id, kind, model, attempt, status, prompt_version_id, latency_ms, tokens_in, tokens_out, "
               "cost_usd, created_at) SELECT %s, %s, %s, 1, %s, id, %s, %s, %s, %s, now() - make_interval(mins => %s) "
               "FROM prompt_versions WHERE kind = %s AND is_active",
               [turn_id, kind, model, status, latency_ms, 1000 if cost else 0, 200 if cost else 0, cost, minutes_ago, kind])


if __name__ == "__main__":
    with psycopg.connect(os.environ["DATABASE_URL"]) as conn:
        clear(conn) if "--xoa" in sys.argv else fill(conn)
    print("Đã gỡ dữ liệu mẫu." if "--xoa" in sys.argv else
          f"Đã nạp 32 người học mẫu, 41 phiên, 205 lời gọi AI. Đăng nhập thử: mau01@example.com, mật khẩu {PASSWORD}.")
