"""Tổng kết và lịch sử phiên luyện (PB-33, PB-34, SRS FR-SUM-01..05).

Mọi con số tính từ góp ý đã lưu của từng lượt, không gọi AI, nên cộng tay từ các lượt là ra đúng số trên trang tổng kết.
"""
import asyncio
from collections import Counter
from datetime import datetime
from typing import Literal

from fastapi import APIRouter, Request, Response
from psycopg.types.json import Jsonb
from pydantic import BaseModel

from app.analysis import ErrorType
from app.auth import CurrentUser
from app.conversation import Feedback, grading, taking, turns_with_feedback
from app.db import Db
from app.errors import ApiError
from app.scenarios import ScenarioDetail

router = APIRouter(prefix="/api/v1", tags=["Tổng kết"])

# Cách quy đổi ra thang 0-100 (FR-SUM-01, chờ sinh viên chốt). Muốn đổi thì chỉ sửa ở đây.
ERROR_COST = 25  # ngữ pháp: câu không lỗi được 100, mỗi lỗi trừ 25 (một câu nêu tối đa 3 lỗi)
RELEVANCE_POINTS = {"relevant": 100, "partially_relevant": 50, "off_topic": 0}
FULL_SPEED = 100  # độ trôi chảy: nói từ 100 từ/phút trở lên được 100, chậm hơn thì điểm bằng số từ/phút
PAUSE_COST = 10  # mỗi lần ngừng dài trừ 10


def average(points: list[int | None]) -> int | None:
    """Trung bình cộng, làm tròn như tính tay (phần lẻ từ 0,5 thì lên). Bỏ qua chỗ trống; trống hết thì để trống."""
    points = [p for p in points if p is not None]
    return int(sum(points) / len(points) + 0.5) if points else None


def summarize(turns: list[dict], target_vocab: list[str], milestones: list[dict]) -> tuple[dict, dict]:
    """Điểm 4 tiêu chí và phần còn lại của trang tổng kết. Lượt chưa chấm được thì không tính, không đoán điểm."""
    graded = [t for t in turns if t["feedback"]]
    feedback = [t["feedback"] for t in graded]
    used = {word for f in feedback for word in f["vocab"]["used"]}
    scores = {
        "grammar": average([100 - ERROR_COST * len(f["errors"]) for f in feedback]),
        "relevance": average([RELEVANCE_POINTS[f["relevance"]["label"]] for f in feedback]),
        # Từ vựng tính cho cả phiên: đã dùng bao nhiêu phần trăm số từ mục tiêu.
        "vocab": average([100 * (word in used) for word in target_vocab]) if feedback else None,
        "fluency": average([max(0, min(FULL_SPEED, f["fluency"]["words_per_minute"]) - PAUSE_COST * f["fluency"]["long_pauses"])
                            for f in feedback if f["fluency"]]),
    }
    errors = [e for f in feedback for e in f["errors"]]
    reached = {m for f in feedback for m in f["milestones_reached"]}
    return scores, {
        "top_errors": [{"type": kind, "count": count,
                        "example": next(f"{e['span']} → {e['correction']}" for e in errors if e["type"] == kind)}
                       for kind, count in Counter(e["type"] for e in errors).most_common(3)],
        "milestones_completed": [m["id"] for m in milestones if m["id"] in reached],
        "sentences_to_retry": [{"original": t["transcript"], "suggested": t["feedback"]["corrected"]}
                               for t in graded if t["feedback"]["errors"]],
    }


class SessionItem(BaseModel):
    """Một dòng trong lịch sử."""
    session_id: int
    title_vi: str
    mode: Literal["practice", "simulation"]
    ended_at: datetime
    score: int | None  # trung bình các tiêu chí có điểm; trống khi không lượt nào chấm được


class Scores(BaseModel):
    overall: int | None
    grammar: int | None
    relevance: int | None
    vocab: int | None
    fluency: int | None  # trống khi câu nào cũng quá ngắn để đo tốc độ


class TopError(BaseModel):
    type: ErrorType
    count: int
    example: str


class Retry(BaseModel):
    original: str
    suggested: str


class ShownTurn(BaseModel):
    turn_id: int
    turn_no: int
    transcript: str
    ai_reply: str | None
    feedback: Feedback | None  # trống là không chấm được


class SessionDetail(BaseModel):
    session_id: int
    mode: Literal["practice", "simulation"]
    ended_at: datetime
    scenario: ScenarioDetail  # bản chép lúc bắt đầu phiên, nên phiên cũ không đổi khi tình huống được sửa
    scores: Scores
    top_errors: list[TopError]
    milestones_completed: list[str]
    sentences_to_retry: list[Retry]
    turns: list[ShownTurn]


@router.post("/sessions/{session_id}/end", response_model=SessionDetail)
async def end_session(request: Request, session_id: int, user: CurrentUser):
    """Kết thúc phiên và trả tổng kết. Gọi lại phiên đã kết thúc thì nhận lại đúng tổng kết đó.
    Phiên chưa có lượt nói nào thì xóa, trả 204: không có tổng kết, không vào lịch sử (FR-CONV-07)."""
    pool, mine = request.app.state.pool, ("t.session_id = %s AND s.user_id = %s", session_id, user["id"])
    # Chờ tới khi không còn lượt nào đang gửi hay đang chấm, để tổng kết đủ lượt. Phải xem lại sau mỗi lần chờ: mạng chậm
    # thì câu cuối tới máy chủ sau lúc bấm Kết thúc. Mỗi lượt có hạn 28 giây. Không giữ kết nối CSDL trong lúc chờ.
    while True:
        jobs = [job for key, job in taking.items() if key[:2] == (user["id"], session_id)]
        async with pool.connection() as db:
            turns = await turns_with_feedback(db, *mine)
        jobs += [grading[t["turn_id"]] for t in turns if t["turn_id"] in grading]
        if not jobs:
            break
        await asyncio.wait(jobs)

    async with pool.connection() as db:
        # FOR UPDATE: bấm Kết thúc hai lần liền thì lần sau chờ lần trước ghi xong.
        result = await db.execute("SELECT ended_at, scenario_snapshot AS scenario FROM sessions "
                                  "WHERE id = %s AND user_id = %s FOR UPDATE", [session_id, user["id"]])
        session = await result.fetchone()
        if session and session["ended_at"] is None:
            turns = await turns_with_feedback(db, *mine)
            if not turns:
                await db.execute("DELETE FROM sessions WHERE id = %s", [session_id])
                return Response(status_code=204)
            scores, summary = summarize(turns, session["scenario"]["target_vocab"], session["scenario"]["milestones"])
            await db.execute("UPDATE sessions SET ended_at = now(), score_grammar = %s, score_relevance = %s, "
                             "score_vocab = %s, score_fluency = %s, summary = %s WHERE id = %s",
                             [*scores.values(), Jsonb(summary), session_id])
            await db.execute("INSERT INTO study_days (user_id) VALUES (%s) ON CONFLICT DO NOTHING", [user["id"]])
        return await get_session(session_id, user, db)


def scores_of(session: dict) -> dict:
    scores = {name: session[f"score_{name}"] for name in ("grammar", "relevance", "vocab", "fluency")}
    return {"overall": average(list(scores.values())), **scores}


@router.get("/sessions", response_model=list[SessionItem])
async def list_sessions(user: CurrentUser, db: Db):
    """Lịch sử các phiên đã kết thúc, mới nhất trước.
    ponytail: trả hết một lần; người học có hàng trăm phiên thì mới cần chia trang."""
    result = await db.execute("SELECT *, id AS session_id, scenario_snapshot->>'title_vi' AS title_vi FROM sessions "
                              "WHERE user_id = %s AND ended_at IS NOT NULL ORDER BY ended_at DESC", [user["id"]])
    return [{**row, "score": scores_of(row)["overall"]} for row in await result.fetchall()]


@router.get("/sessions/{session_id}", response_model=SessionDetail)
async def get_session(session_id: int, user: CurrentUser, db: Db):
    """Tổng kết và góp ý từng lượt của một phiên đã kết thúc."""
    result = await db.execute("SELECT *, id AS session_id, scenario_snapshot AS scenario FROM sessions "
                              "WHERE id = %s AND user_id = %s AND ended_at IS NOT NULL", [session_id, user["id"]])
    session = await result.fetchone()
    if session is None:
        raise ApiError(404, "not_found", "Không tìm thấy phiên luyện này.")
    turns = await turns_with_feedback(db, "t.session_id = %s AND s.user_id = %s", session_id, user["id"])
    return {**session, **session["summary"], "scores": scores_of(session), "turns": turns}
