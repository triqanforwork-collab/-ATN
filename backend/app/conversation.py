"""Hội thoại: bắt đầu phiên, gửi một lượt nói, lấy góp ý, gửi lại lượt hỏng (SRS mục 3.6, 3.7, 6.3).

Một lượt nói: nhận dạng giọng nói → lưu lượt → gọi song song nhập vai và phân tích → có lời đáp thì trả ngay.
Phân tích chạy tiếp ở nền; ứng dụng hỏi kết quả bằng GET /turns/{id}/feedback.
"""
import asyncio
import time
from pathlib import Path
from typing import Annotated, Literal, LiteralString

import psycopg
from fastapi import APIRouter, FastAPI, Form, Request, Response, UploadFile
from psycopg.types.json import Jsonb
from pydantic import BaseModel

from app import llm, stt
from app.analysis import ErrorType, Relevance, fluency, used_vocab
from app.auth import CurrentUser
from app.db import Db
from app.errors import ApiError, log

router = APIRouter(prefix="/api/v1", tags=["Hội thoại"])

AUDIO_DIR = Path("/data/audio")  # thư mục trên volume recordings (compose.yaml), mỗi người học một thư mục con
AUDIO_TYPES = {".m4a", ".wav", ".webm"}
MAX_BYTES = 5 * 1024 * 1024
TURN_SECONDS = 28  # giây tối đa cho mọi lời gọi AI của một lượt: ứng dụng chờ 30 giây (NFR-03), chừa 2 giây cho đường truyền

# Việc đang chạy. Nhờ hai bảng này, ứng dụng gửi lại một lượt đang xử lý thì chờ chung kết quả, và GET feedback
# phân biệt được "đang chấm" với "không chấm được". asyncio cũng không tự giữ việc chạy nền, phải có chỗ giữ hộ.
# ponytail: nằm trong bộ nhớ nên chỉ đúng khi chạy một tiến trình, như compose.yaml đang làm. Cần nhiều tiến trình
# thì chuyển trạng thái này vào bảng turns.
taking: dict[tuple[int, int, int], asyncio.Task] = {}  # (người học, phiên, số thứ tự lượt)
grading: dict[int, asyncio.Task] = {}  # mã lượt


def run(jobs: dict, key, work) -> asyncio.Task:
    """Cho một việc chạy ngay và ghi nó vào jobs tới khi xong."""
    job = jobs[key] = asyncio.create_task(work)
    job.add_done_callback(lambda _: jobs.pop(key))
    return job


class NewSession(BaseModel):
    scenario_id: str
    mode: Literal["practice", "simulation"]


@router.post("/sessions", status_code=201)
async def start_session(new: NewSession, user: CurrentUser, db: Db):
    """Bắt đầu phiên. Phiên giữ bản chép tình huống và hai prompt đang dùng, sau này có sửa thì phiên này không đổi."""
    if user["consent_at"] is None:
        raise ApiError(403, "consent_required", "Bạn cần đồng ý xử lý dữ liệu trước khi luyện nói.")
    result = await db.execute("""
        INSERT INTO sessions (user_id, scenario_id, scenario_snapshot, mode, roleplay_prompt_id, analysis_prompt_id)
        SELECT %s, s.id, to_jsonb(s), %s::practice_mode,
               (SELECT id FROM prompt_versions WHERE kind = 'roleplay' AND is_active),
               (SELECT id FROM prompt_versions WHERE kind = 'analysis' AND is_active)
        FROM scenarios s WHERE s.id = %s AND s.status = 'visible'
        RETURNING id AS session_id, scenario_snapshot->'opening_line' AS opening_line,
                  scenario_snapshot->'milestones' AS milestones, scenario_snapshot->'target_vocab' AS target_vocab
        """, [user["id"], new.mode, new.scenario_id])
    session = await result.fetchone()
    if session is None:
        raise ApiError(404, "not_found", "Không tìm thấy tình huống này.")
    return session


class Turn(BaseModel):
    turn_id: int
    turn_no: int
    transcript: str
    ai_reply: str


@router.post("/sessions/{session_id}/turns", status_code=201)
async def send_turn(request: Request, user: CurrentUser, session_id: int, audio: UploadFile,
                    turn_no: Annotated[int, Form(ge=1, le=32767)]) -> Turn:
    """Gửi bản ghi của một câu nói, nhận câu đã nhận dạng và lời đáp của AI. Gửi lại cùng turn_no thì nhận lại lượt đã lưu."""
    suffix = Path(audio.filename or "").suffix.lower()
    if suffix not in AUDIO_TYPES or audio.size > MAX_BYTES:
        raise ApiError(422, "invalid_audio", "Bản ghi phải là tệp m4a, wav hoặc webm, nặng tối đa 5 MB.")
    recording = await audio.read()
    # Khóa có mã người học, nên đoán đúng số phiên của người khác cũng không ghé vào xem kết quả được.
    key = (user["id"], session_id, turn_no)
    return await (taking.get(key) or run(taking, key, take_turn(request.app, *key, recording, suffix)))


@router.post("/turns/{turn_id}/retry")
async def retry_turn(request: Request, turn_id: int, user: CurrentUser) -> Turn:
    """Gọi lại phần còn thiếu của một lượt (lời đáp, góp ý) sau khi AI hỏng. Người học không phải nói lại."""
    # Tự mượn kết nối rồi trả ngay thay vì dùng Db, vì sau đó còn chờ AI.
    async with request.app.state.pool.connection() as db:
        result = await db.execute("SELECT t.session_id, t.turn_no FROM turns t JOIN sessions s ON s.id = t.session_id "
                                  "WHERE t.id = %s AND s.user_id = %s", [turn_id, user["id"]])
        turn = await result.fetchone()
    if turn is None:
        raise ApiError(404, "not_found", "Không tìm thấy lượt nói này.")
    key = (user["id"], turn["session_id"], turn["turn_no"])
    return await (taking.get(key) or run(taking, key, take_missing(request.app, *key, turn_id)))


async def take_turn(app: FastAPI, user_id: int, session_id: int, turn_no: int, recording: bytes, suffix: str) -> Turn:
    """Lượt mới: nhận dạng, lưu, rồi gọi LLM. Lượt đã lưu thì trả lại thứ đã có, không gọi gì."""
    deadline = time.monotonic() + TURN_SECONDS
    session, turns = await load(app, user_id, session_id, turn_no)
    if turns and turns[-1]["turn_no"] == turn_no:
        return answer(turns[-1])

    transcript, words = await stt.transcribe(app.state.http, recording, suffix)
    path = f"{user_id}/{session_id}-{turn_no}{suffix}"
    async with app.state.pool.connection() as db:
        # Xem lại phiên còn mở không, vì có thể đã kết thúc trong lúc nhận dạng. FOR SHARE: phiên đang được kết thúc ở
        # end_session (summary.py) thì chờ xong mới xem, nên không có câu nào lọt vào sau khi đã chốt điểm.
        result = await db.execute(
            "INSERT INTO turns (session_id, turn_no, audio_path, transcript, words, words_per_minute, long_pauses) "
            "SELECT id, %s, %s, %s, %s, %s, %s FROM sessions WHERE id = %s AND ended_at IS NULL FOR SHARE "
            "RETURNING id, turn_no, transcript, ai_reply",
            [turn_no, path, transcript, Jsonb(words), *fluency(words), session_id])
        turn = await result.fetchone()
        if turn is None:
            raise ApiError(409, "session_ended", "Phiên luyện này đã kết thúc.")
        # Ghi tệp trước khi lưu CSDL: ghi hỏng thì lượt cũng bị hủy, không có lượt nào trỏ tới tệp không tồn tại.
        await asyncio.to_thread(save_recording, AUDIO_DIR / path, recording)
    return await call_llm(app, session, [*turns, turn], deadline, to_grade=True)


async def take_missing(app: FastAPI, user_id: int, session_id: int, turn_no: int, turn_id: int) -> Turn:
    """Gửi lại một lượt đã lưu."""
    deadline = time.monotonic() + TURN_SECONDS
    still_grading = turn_id in grading  # xem trước khi đọc CSDL, cùng lý do như ở get_feedback
    session, turns = await load(app, user_id, session_id, turn_no)
    graded = turns[-1]["milestones_reached"] is not None
    return await call_llm(app, session, turns, deadline, to_grade=not graded and not still_grading)


async def load(app: FastAPI, user_id: int, session_id: int, turn_no: int) -> tuple[dict, list[dict]]:
    """Phiên đang diễn ra và các lượt từ đầu tới turn_no."""
    # Mỗi lần chỉ mượn kết nối CSDL một lúc ngắn. Giữ suốt lúc chờ AI thì 10 kết nối chỉ đủ cho 10 người nói cùng lúc.
    async with app.state.pool.connection() as db:
        result = await db.execute("""
            SELECT s.scenario_snapshot AS scenario, s.ended_at,
                   jsonb_build_object('id', r.id, 'content', r.content) AS roleplay_prompt,
                   jsonb_build_object('id', a.id, 'content', a.content) AS analysis_prompt
            FROM sessions s
            JOIN prompt_versions r ON r.id = s.roleplay_prompt_id
            JOIN prompt_versions a ON a.id = s.analysis_prompt_id
            WHERE s.id = %s AND s.user_id = %s""", [session_id, user_id])
        session = await result.fetchone()
        result = await db.execute("""
            SELECT t.id, t.turn_no, t.transcript, t.ai_reply, f.milestones_reached
            FROM turns t LEFT JOIN feedback f ON f.turn_id = t.id
            WHERE t.session_id = %s AND t.turn_no <= %s ORDER BY t.turn_no""", [session_id, turn_no])
        turns = await result.fetchall()
    if session is None:
        raise ApiError(404, "not_found", "Không tìm thấy phiên luyện này.")
    if session["ended_at"]:
        raise ApiError(409, "session_ended", "Phiên luyện này đã kết thúc.")
    return session, turns


async def call_llm(app: FastAPI, session: dict, turns: list[dict], deadline: float, to_grade: bool) -> Turn:
    """Gọi LLM cho lượt cuối trong turns: chấm ở nền nếu to_grade, tạo lời đáp nếu chưa có."""
    *earlier, turn = turns
    scenario = session["scenario"]
    history, done = [("ai", scenario["opening_line"])], set()
    for old in earlier:
        history.append(("learner", old["transcript"]))
        if old["ai_reply"]:
            history.append(("ai", old["ai_reply"]))
        done.update(old["milestones_reached"] or [])
    ai_line = next(text for who, text in reversed(history) if who == "ai")
    history.append(("learner", turn["transcript"]))

    calls = llm.TurnCalls(app.state.http, app.state.pool, turn["id"], deadline)
    if to_grade:
        run(grading, turn["id"], grade(calls, session["analysis_prompt"], scenario, ai_line, turn["transcript"]))
    if turn["ai_reply"] is None:
        try:
            turn["ai_reply"] = await llm.reply(calls, session["roleplay_prompt"], scenario, history, done)
        except llm.LlmError as e:
            log.error("Lượt %s không có lời đáp: %s", turn["id"], e)
        else:
            async with app.state.pool.connection() as db:
                await db.execute("UPDATE turns SET ai_reply = %s WHERE id = %s", [turn["ai_reply"], turn["id"]])
    return answer(turn)


def save_recording(path: Path, recording: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(recording)


def answer(turn: dict) -> Turn:
    if turn["ai_reply"] is None:
        raise ApiError(503, "llm_unavailable", "Dịch vụ AI đang gặp sự cố nên WeeSay chưa trả lời được. "
                                               "Câu nói của bạn đã được giữ lại.",
                       turn_id=turn["id"], transcript=turn["transcript"])
    return Turn(turn_id=turn["id"], turn_no=turn["turn_no"], transcript=turn["transcript"], ai_reply=turn["ai_reply"])


async def grade(calls: llm.TurnCalls, prompt: dict, scenario: dict, ai_line: str, transcript: str) -> None:
    """Chấm một lượt và lưu góp ý. Hỏng thì chỉ ghi log, không lưu gì: không bao giờ có góp ý giả."""
    turn_id = calls.turn_id
    try:
        result = await llm.analyze(calls, prompt, scenario, ai_line, transcript)
        errors = sorted(result.grammar.errors, key=lambda e: not e.affects_meaning)  # lỗi làm sai nghĩa đứng trước
        async with calls.pool.connection() as db, db.cursor() as cursor:
            await cursor.execute(
                "INSERT INTO feedback (turn_id, praise_vi, corrected, relevance, relevance_reason_vi, milestones_reached, raw) "
                "VALUES (%s, %s, %s, %s, %s, %s, %s)",
                [turn_id, result.praise_vi, result.grammar.corrected, result.relevance.label, result.relevance.reason_vi,
                 result.milestones_reached, Jsonb(result.model_dump())])
            await cursor.executemany(
                "INSERT INTO errors (turn_id, position, error_type, span, correction, explanation_vi, affects_meaning, "
                "needs_context) VALUES (%s, %s, %s, %s, %s, %s, %s, %s)",
                [(turn_id, i, e.type, e.span, e.correction, e.explanation_vi, e.affects_meaning, e.needs_context)
                 for i, e in enumerate(errors, 1)])
            await cursor.executemany(
                "INSERT INTO vocab_usage (turn_id, word) VALUES (%s, %s)",
                [(turn_id, word) for word in used_vocab(transcript, scenario["target_vocab"])])
    except llm.LlmError as e:
        log.error("Lượt %s không chấm được: %s", turn_id, e)
    except psycopg.Error as e:  # chỉ ghi tên lỗi: nội dung lỗi của PostgreSQL có in cả dòng dữ liệu, tức là cả câu nói
        log.error("Lượt %s chấm được nhưng không lưu được: %s", turn_id, type(e).__name__)


class ShownError(BaseModel):
    span: str
    correction: str
    type: ErrorType
    explanation_vi: str


class ShownVocab(BaseModel):
    used: list[str]
    unused: list[str]


class Fluency(BaseModel):
    words_per_minute: int
    long_pauses: int


class Feedback(BaseModel):
    status: Literal["green", "yellow"]
    praise_vi: str
    corrected: str
    errors: list[ShownError]
    relevance: Relevance
    vocab: ShownVocab
    fluency: Fluency | None
    milestones_reached: list[str]


async def turns_with_feedback(db: Db, where: LiteralString, *params) -> list[dict]:
    """Các lượt nói kèm góp ý, dùng cho cả một lượt (dưới đây) lẫn cả phiên (summary.py) nên hai nơi luôn hiện giống nhau.
    Lượt chưa chấm được thì feedback là None."""
    result = await db.execute("""
        SELECT t.*, f.praise_vi, f.corrected, f.relevance, f.relevance_reason_vi, f.milestones_reached,
               s.scenario_snapshot->'target_vocab' AS target_vocab,
               ARRAY(SELECT word FROM vocab_usage WHERE turn_id = t.id) AS used_now,
               ARRAY(SELECT v.word FROM vocab_usage v JOIN turns earlier ON earlier.id = v.turn_id
                     WHERE earlier.session_id = t.session_id AND earlier.turn_no <= t.turn_no) AS used_so_far,
               ARRAY(SELECT jsonb_build_object('span', span, 'correction', correction, 'type', error_type,
                                               'explanation_vi', explanation_vi)
                     FROM errors WHERE turn_id = t.id ORDER BY position) AS errors
        FROM turns t JOIN sessions s ON s.id = t.session_id LEFT JOIN feedback f ON f.turn_id = t.id
        WHERE """ + where + " ORDER BY t.turn_no", params)
    return [{"turn_id": row["id"], "turn_no": row["turn_no"], "transcript": row["transcript"], "ai_reply": row["ai_reply"],
             "feedback": None if row["relevance"] is None else shown(row)} for row in await result.fetchall()]


def shown(row: dict) -> dict:
    """Góp ý của một lượt ở dạng ứng dụng nhận (Feedback)."""
    return {
        # FR-FB-01: chưa dùng từ mục tiêu hoặc nói chậm thì vẫn xanh.
        "status": "yellow" if row["errors"] or row["relevance"] != "relevant" else "green",
        "praise_vi": row["praise_vi"],
        "corrected": row["corrected"],
        "errors": row["errors"],
        "relevance": {"label": row["relevance"], "reason_vi": row["relevance_reason_vi"]},
        # Chưa dùng là chưa dùng lần nào từ đầu phiên tới lượt này.
        "vocab": {"used": [w for w in row["target_vocab"] if w in row["used_now"]],
                  "unused": [w for w in row["target_vocab"] if w not in row["used_so_far"]]},
        # Trống khi câu quá ngắn để đo tốc độ.
        "fluency": None if row["words_per_minute"] is None else
                   {"words_per_minute": row["words_per_minute"], "long_pauses": row["long_pauses"]},
        "milestones_reached": row["milestones_reached"],
    }


@router.get("/turns/{turn_id}/feedback", response_model=Feedback)
async def get_feedback(turn_id: int, user: CurrentUser, db: Db):
    """Góp ý của một lượt. Ứng dụng hỏi mỗi giây: 202 là đang chấm, 200 là đã có góp ý, 503 là không chấm được."""
    still_grading = turn_id in grading  # xem trước khi đọc CSDL: vừa chấm xong ở giữa thì lần đọc sau vẫn thấy kết quả
    turns = await turns_with_feedback(db, "t.id = %s AND s.user_id = %s", turn_id, user["id"])
    if not turns:
        raise ApiError(404, "not_found", "Không tìm thấy lượt nói này.")
    if turns[0]["feedback"]:
        return turns[0]["feedback"]
    if still_grading:
        return Response(status_code=202)
    raise ApiError(503, "llm_unavailable", "Dịch vụ AI đang gặp sự cố nên WeeSay chưa chấm được câu này.")
