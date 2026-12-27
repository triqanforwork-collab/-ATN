"""PB-44, PB-45: số liệu của web quản trị (SRS FR-ADM-14..24). Chỉ đọc. Ngày tính theo giờ Việt Nam."""
import csv
import io
import os
from typing import Literal

from fastapi import APIRouter, Response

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
    """Trang tổng quan (FR-ADM-14..18)."""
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
    errors = await result.fetchall()
    result = await db.execute("""
        SELECT s.id AS session_id, u.full_name AS user_name, s.scenario_snapshot->>'title_vi' AS scenario_title_vi, count(*) AS turns
        FROM feedback f JOIN turns t ON t.id = f.turn_id JOIN sessions s ON s.id = t.session_id JOIN users u ON u.id = s.user_id
        WHERE f.flagged_at IS NOT NULL GROUP BY s.id, u.full_name ORDER BY max(f.flagged_at) DESC LIMIT 5""")
    return {"users": {"total": n["users"], "active": n["active"]},
            "sessions": {"total": n["sessions"], "last_7_days": n["last_7_days"]},
            "visible_scenarios": n["visible_scenarios"], "ai_cost_usd": n["ai_cost_usd"], "sessions_by_day": days,
            "modes": {"practice": n["practice"], "simulation": n["simulation"]}, "errors": errors,
            "flagged": await result.fetchall()}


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
    result = await db.execute("""
        SELECT turn_id, raw, CASE WHEN flagged_at IS NOT NULL THEN jsonb_build_object('note', flag_note, 'at', flagged_at,
                   'by', (SELECT full_name FROM users WHERE id = flagged_by)) END AS flag
        FROM feedback JOIN turns t ON t.id = turn_id WHERE session_id = %s""", [session_id])
    extra = {row.pop("turn_id"): row for row in await result.fetchall()}
    turns = await turns_with_feedback(db, "t.session_id = %s", session_id)
    return session_row(session) | {"turns": [t | extra.get(t["turn_id"], {"raw": None, "flag": None}) for t in turns]}


# ===== Theo dõi AI (FR-ADM-21..24) =====

WARN_RATE = 0.01  # tỉ lệ (lỗi + hết thời gian) từ mức này trở lên thì cảnh báo (FR-ADM-23)
RECENT_CALLS = f"llm_calls WHERE created_at >= {since(30)}"


@router.get("/llm/stats")
async def llm_stats(admin: CurrentAdmin, db: Db):
    """Số liệu 30 ngày của từng mô hình. p50, p95 tính cả lời gọi hỏng vì người học cũng phải chờ những lần đó."""
    def cost_per_call(kind: str) -> str:
        """Tiền trung bình cho một lần gọi thành công, gồm cả tiền của lần hỏng; chưa có lần nào thành công thì trống."""
        return (f"sum(cost_usd) FILTER (WHERE kind = '{kind}') / "
                f"nullif(count(*) FILTER (WHERE kind = '{kind}' AND status = 'ok'), 0)")

    result = await db.execute(f"""
        SELECT model, count(*) AS calls,
               round(percentile_cont(0.5) WITHIN GROUP (ORDER BY latency_ms))::int AS p50_ms,
               round(percentile_cont(0.95) WITHIN GROUP (ORDER BY latency_ms))::int AS p95_ms,
               count(*) FILTER (WHERE status = 'error') AS errors, count(*) FILTER (WHERE status = 'timeout') AS timeouts,
               count(*) FILTER (WHERE status = 'invalid_json') AS invalid_json,
               sum(tokens_in) AS tokens_in, sum(tokens_out) AS tokens_out, sum(cost_usd)::float8 AS cost_usd,
               (1000 * ({cost_per_call("roleplay")} + {cost_per_call("analysis")}))::float8 AS cost_per_1000_turns
        FROM {RECENT_CALLS} GROUP BY model ORDER BY count(*) DESC, model""")
    # ponytail: mô hình chính lấy từ .env cho tới khi có trang cấu hình mô hình (PB-46).
    primary = os.environ.get("GEMINI_MODEL")
    return {"items": [m | {"is_primary": m["model"] == primary, "warn": (m["errors"] + m["timeouts"]) / m["calls"] >= WARN_RATE}
                      for m in await result.fetchall()]}


@router.get("/llm/calls")
async def llm_calls(admin: CurrentAdmin, db: Db, paging: Paging):
    """Các lời gọi trong 30 ngày, mới nhất đứng trước."""
    return await page_of(db, "created_at, model, kind, attempt, status, latency_ms, tokens_in, tokens_out, "
                             "cost_usd::float8 AS cost_usd", RECENT_CALLS, "created_at DESC, id DESC", paging)


@router.get("/llm/calls.csv", response_class=Response)
async def llm_calls_csv(admin: CurrentAdmin, db: Db):
    """Mọi lời gọi trong 30 ngày. Chỉ có số liệu, không có câu nói hay định danh người học (FR-ADM-24).
    ponytail: dựng cả tệp trong bộ nhớ; tới hàng trăm nghìn lời gọi mỗi tháng thì mới cần gửi dần."""
    result = await db.execute(f"""
        SELECT to_char(created_at AT TIME ZONE {VN}, 'YYYY-MM-DD"T"HH24:MI:SS') || '+07:00' AS thoi_gian, model AS mo_hinh,
               kind AS loai, latency_ms AS do_tre_ms, tokens_in AS token_vao, tokens_out AS token_ra, cost_usd AS chi_phi_usd,
               status AS trang_thai
        FROM {RECENT_CALLS} ORDER BY created_at DESC, id DESC""")
    file = io.StringIO()
    writer = csv.DictWriter(file, [column.name for column in result.description])
    writer.writeheader()
    writer.writerows(await result.fetchall())
    return Response(file.getvalue(), media_type="text/csv")
