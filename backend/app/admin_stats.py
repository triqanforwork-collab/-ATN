"""PB-44, PB-45: số liệu của web quản trị (SRS FR-ADM-14..24). Chỉ đọc. Ngày tính theo giờ Việt Nam."""
from fastapi import APIRouter

from app.auth import CurrentAdmin
from app.db import Db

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
