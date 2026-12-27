"""PB-44, PB-45: số liệu của web quản trị (SRS FR-ADM-14..24). Chỉ đọc. Ngày tính theo giờ Việt Nam."""
from typing import Literal

from fastapi import APIRouter

from app.admin import Paging, page_of
from app.auth import CurrentAdmin
from app.conversation import turns_with_feedback
from app.db import Db
from app.errors import ApiError
from app.summary import scores_of

router = APIRouter(prefix="/api/v1/admin", tags=["Quản trị"])

VN = "'Asia/Ho_Chi_Minh'"
TODAY = f"(now() AT TIME ZONE {VN})::date"
# Phiên mở ra rồi thoát, chưa nói câu nào, không tính vào số liệu nào.
SPOKEN = "EXISTS (SELECT FROM turns WHERE session_id = s.id)"


def since(days: int) -> str:
    """Đoạn SQL cho 00:00 giờ Việt Nam của ngày đầu trong `days` ngày gần nhất, hôm nay là ngày cuối."""
    # Phải ép ::timestamp: để nguyên date thì PostgreSQL hiểu là 00:00 UTC, lệch 7 giờ.
    return f"(({TODAY} - {days - 1})::timestamp AT TIME ZONE {VN})"


@router.get("/overview")
async def overview(admin: CurrentAdmin, db: Db):
    """Trang tổng quan (FR-ADM-14..17)."""
    result = await db.execute(f"""
        SELECT (SELECT count(*) FROM users WHERE role = 'learner') AS users,
               (SELECT count(*) FROM users WHERE role = 'learner' AND NOT is_locked) AS active,
               (SELECT count(*) FROM scenarios WHERE status = 'visible') AS visible_scenarios,
               (SELECT coalesce(sum(cost_usd), 0)::float8 FROM llm_calls WHERE created_at >= {since(30)}) AS ai_cost_usd,
               count(*) AS sessions, count(*) FILTER (WHERE started_at >= {since(7)}) AS last_7_days,
               count(*) FILTER (WHERE mode = 'practice') AS practice, count(*) FILTER (WHERE mode = 'simulation') AS simulation
        FROM sessions s WHERE {SPOKEN}""")
    n = await result.fetchone()
    # generate_series để ngày không có phiên nào vẫn hiện số 0.
    result = await db.execute(f"""
        SELECT day::date AS date, count(s.id) AS count FROM generate_series({TODAY} - 13, {TODAY}, interval '1 day') AS day
        LEFT JOIN sessions s ON (s.started_at AT TIME ZONE {VN})::date = day::date AND {SPOKEN}
        GROUP BY day ORDER BY day""")
    days = await result.fetchall()
    result = await db.execute(f"""
        SELECT error_type AS type, count(*) AS count FROM errors JOIN turns t ON t.id = turn_id
        WHERE t.created_at >= {since(30)} GROUP BY error_type ORDER BY count(*) DESC, error_type""")
    return {"users": {"total": n["users"], "active": n["active"]},
            "sessions": {"total": n["sessions"], "last_7_days": n["last_7_days"]},
            "visible_scenarios": n["visible_scenarios"], "ai_cost_usd": n["ai_cost_usd"], "sessions_by_day": days,
            "modes": {"practice": n["practice"], "simulation": n["simulation"]}, "errors": await result.fetchall()}


# ===== Phiên luyện (FR-ADM-19, 20) =====

# Tên tình huống lấy từ bản chép của phiên vì tình huống có thể đã đổi tên hoặc bị xóa.
SESSION = """id, started_at, (SELECT full_name FROM users WHERE id = s.user_id) AS user_name,
    scenario_snapshot->>'title_vi' AS scenario_title_vi, mode, score_grammar, score_relevance, score_vocab, score_fluency,
    (SELECT count(*) FROM turns WHERE session_id = s.id) AS turns,
    ARRAY(SELECT DISTINCT model FROM llm_calls c JOIN turns t ON t.id = c.turn_id
          WHERE t.session_id = s.id AND c.kind = 'analysis' AND c.status = 'ok' ORDER BY model) AS models,
    (SELECT count(*) FROM feedback f JOIN turns t ON t.id = f.turn_id
     WHERE t.session_id = s.id AND f.flagged_at IS NOT NULL) AS flagged"""


def session_row(row: dict) -> dict:
    """Thay 4 cột điểm bằng điểm trung bình; phiên chưa kết thúc thì trống."""
    return {k: v for k, v in row.items() if not k.startswith("score_")} | {"score": scores_of(row)["overall"]}


@router.get("/sessions")
async def list_sessions(admin: CurrentAdmin, db: Db, paging: Paging, mode: Literal["practice", "simulation"] | None = None,
                        flagged: bool = False):
    """Phiên luyện của mọi người học, mới nhất đứng trước. flagged=true là chỉ lấy phiên có lượt bị đánh dấu góp ý sai."""
    page = await page_of(
        db, SESSION,
        f"""sessions s WHERE {SPOKEN} AND (%(mode)s::practice_mode IS NULL OR mode = %(mode)s::practice_mode)
            AND (NOT %(flagged)s OR EXISTS (SELECT FROM feedback f JOIN turns t ON t.id = f.turn_id
                                            WHERE t.session_id = s.id AND f.flagged_at IS NOT NULL))""",
        "started_at DESC, id DESC", paging | {"mode": mode, "flagged": flagged})
    return page | {"items": [session_row(row) for row in page["items"]]}


@router.get("/sessions/{session_id}")
async def session_detail(session_id: int, admin: CurrentAdmin, db: Db):
    """Từng lượt của một phiên: góp ý đúng như người học thấy, kèm đầu ra thô của AI."""
    result = await db.execute(f"SELECT {SESSION} FROM sessions s WHERE id = %s AND {SPOKEN}", [session_id])
    session = await result.fetchone()
    if session is None:
        raise ApiError(404, "not_found", "Không tìm thấy phiên luyện này.")
    result = await db.execute("SELECT turn_id, raw FROM feedback JOIN turns t ON t.id = turn_id WHERE session_id = %s", [session_id])
    raw = {row["turn_id"]: row["raw"] for row in await result.fetchall()}
    turns = await turns_with_feedback(db, "t.session_id = %s", session_id)
    return session_row(session) | {"turns": [t | {"raw": raw.get(t["turn_id"])} for t in turns]}
