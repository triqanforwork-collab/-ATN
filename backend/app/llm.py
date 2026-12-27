"""Lớp trung gian LLM: phần còn lại của backend chỉ gọi reply() và analyze(), không biết đang dùng mô hình nào.

Lời gọi hỏng thì thử lại, lần nào cũng ghi vào bảng llm_calls (PB-27). Mới có Gemini; PB-41 thêm GPT và Claude làm dự phòng.
"""
import asyncio
import os
import time
from collections.abc import Callable
from dataclasses import dataclass

import httpx2
import psycopg
from psycopg_pool import AsyncConnectionPool
from pydantic import ValidationError

from app.analysis import AnalysisResult, check_against_input, json_schema
from app.errors import log
from app.prompts import build_analysis_messages, build_roleplay_messages
from app.seed import SCENARIOS

URL = "https://generativelanguage.googleapis.com/v1beta/models/{}:generateContent"
ATTEMPTS = 3  # gọi một lần, hỏng thì thử lại tối đa 2 lần (NFR-02)
RETRY_DELAY = 1  # giây nghỉ trước khi thử lại, vì lỗi hay gặp là máy chủ của mô hình đang quá tải
MIN_SECONDS = 2  # lượt còn ít hơn chừng này giây thì thôi: gọi cũng không kịp có kết quả mà vẫn tốn tiền
# USD cho 1 triệu token: vào, vào nhưng đọc lại từ bộ đệm, ra. Xem ngày 27/12/2026 ở https://ai.google.dev/pricing
PRICES = {"gemini-3.5-flash-lite": (0.30, 0.03, 2.50)}


class LlmError(Exception):
    """Không có câu trả lời dùng được. Nơi gọi phải báo lỗi, không bao giờ tự nghĩ ra kết quả thay thế."""

    def __init__(self, reason: str, status: str = "error"):
        super().__init__(reason)
        self.status = status  # một giá trị của llm_call_status trong schema.sql


@dataclass
class TurnCalls:
    """Những thứ mọi lời gọi LLM của một lượt nói dùng chung."""
    http: httpx2.AsyncClient
    pool: AsyncConnectionPool
    turn_id: int
    deadline: float  # theo time.monotonic(): quá mốc này thì ứng dụng không chờ nữa


@dataclass
class Answer:
    text: str = ""
    tokens_in: int = 0
    tokens_out: int = 0
    cost_usd: float = 0
    finish: str | None = None  # vì sao mô hình dừng, để biết nguyên nhân khi text trống


async def reply(turn: TurnCalls, prompt: dict, scenario: dict, history: list[tuple[str, str]], done: set[str]) -> str:
    """Lời đáp của nhân vật AI. history gồm ("ai" | "learner", câu nói), kết thúc bằng câu người học vừa nói."""
    return await _ask(turn, "roleplay", prompt["id"], build_roleplay_messages(scenario, history, done, prompt["content"]),
                      {}, lambda text: text)


async def analyze(turn: TurnCalls, prompt: dict, scenario: dict, ai_line: str, transcript: str) -> AnalysisResult:
    """Chấm một câu nói. Chỉ trả về kết quả đúng schema và không có chỗ bịa (SRS phụ lục A)."""

    def read(text: str) -> AnalysisResult:
        # Hai lỗi dưới đây chỉ ghi chỗ sai, không ghi nội dung: trong đó có câu nói của người học.
        try:
            result = AnalysisResult.model_validate_json(text)
        except ValidationError as e:
            places = ", ".join(".".join(map(str, x["loc"])) or x["type"] for x in e.errors())
            raise LlmError("JSON sai schema: " + places, "invalid_json") from None
        issues = check_against_input(result, transcript, scenario["target_vocab"], [m["id"] for m in scenario["milestones"]])
        if issues:
            raise LlmError("kết quả có chỗ bịa: " + ", ".join(issue.split(":")[0] for issue in issues), "invalid_json")
        return result

    return await _ask(turn, "analysis", prompt["id"],
                      build_analysis_messages(scenario, ai_line, transcript, SCENARIOS, system=prompt["content"]),
                      {"responseMimeType": "application/json", "responseJsonSchema": json_schema()}, read)


async def _ask(turn: TurnCalls, kind: str, prompt_id: int, messages: list[dict], config: dict, read: Callable):
    """Gọi mô hình tới khi read() đọc được câu trả lời, hết số lần thử hoặc hết giờ của lượt."""
    failure = LlmError("lượt đã hết giờ, chưa kịp gọi")
    for attempt in range(1, ATTEMPTS + 1):
        if attempt > 1:
            await asyncio.sleep(RETRY_DELAY)
        left = turn.deadline - time.monotonic()
        if left < MIN_SECONDS:
            break
        answer, status, started = Answer(), "ok", time.monotonic()
        try:
            answer = await _gemini(turn.http, messages, config, min(turn.http.timeout.read, left))
            if not answer.text:  # ví dụ câu trả lời bị bộ lọc an toàn của Google chặn
                raise LlmError(f"mô hình không trả lời, finishReason {answer.finish}")
            result = read(answer.text)
        except LlmError as e:
            failure, status = e, e.status
            log.warning("Lượt %s, %s lần %s hỏng: %s", turn.turn_id, kind, attempt, e)
        await _record(turn, kind, prompt_id, attempt, status, time.monotonic() - started, answer)
        if status == "ok":
            return result
    raise failure


async def _gemini(http: httpx2.AsyncClient, messages: list[dict], config: dict, seconds: float) -> Answer:
    """Gọi Gemini một lần, chờ tối đa ngần ấy giây."""
    model = os.environ.get("GEMINI_MODEL")
    system, *chat = messages
    body = {
        "systemInstruction": {"parts": [{"text": system["content"]}]},
        "contents": [{"role": "model" if m["role"] == "assistant" else "user", "parts": [{"text": m["content"]}]} for m in chat],
        "generationConfig": config,
    }
    try:
        # Thời gian chờ của thư viện HTTP tính riêng từng chặng (kết nối, gửi, nhận), asyncio.timeout mới tính cả lời gọi.
        async with asyncio.timeout(seconds):
            # Khóa đi trong tiêu đề, không đi trong đường dẫn: đường dẫn hay bị ghi vào log.
            r = await http.post(URL.format(model), json=body, headers={"x-goog-api-key": os.environ.get("GEMINI_API_KEY", "")})
    except (TimeoutError, httpx2.TimeoutException) as e:
        raise LlmError(type(e).__name__, "timeout") from None
    except httpx2.HTTPError as e:  # mất mạng, khóa sai dạng
        raise LlmError(type(e).__name__) from None  # chỉ ghi tên lỗi: nội dung lỗi "khóa sai dạng" có in cả khóa
    if r.is_error:
        raise LlmError(f"HTTP {r.status_code}: {r.text[:300]}")
    try:
        data = r.json()
    except ValueError:
        raise LlmError("mô hình không trả về JSON") from None

    usage = data.get("usageMetadata", {})
    tokens_in, cached = usage.get("promptTokenCount", 0), usage.get("cachedContentTokenCount", 0)
    tokens_out = usage.get("candidatesTokenCount", 0) + usage.get("thoughtsTokenCount", 0)  # suy nghĩ cũng tính tiền
    price_in, price_cached, price_out = PRICES.get(model, (0, 0, 0))  # chưa có giá thì main.py nhắc lúc máy chủ bật
    cost_usd = ((tokens_in - cached) * price_in + cached * price_cached + tokens_out * price_out) / 1e6
    candidate = (data.get("candidates") or [{}])[0]
    text = "".join(part.get("text", "") for part in candidate.get("content", {}).get("parts", [])).strip()
    return Answer(text, tokens_in, tokens_out, cost_usd, candidate.get("finishReason"))


async def _record(turn: TurnCalls, kind: str, prompt_id: int, attempt: int, status: str, seconds: float, answer: Answer) -> None:
    """Ghi một lần gọi vào llm_calls. Ghi hỏng thì chỉ báo trong log: người học vẫn phải nhận được kết quả."""
    try:
        async with turn.pool.connection() as db:
            await db.execute(
                "INSERT INTO llm_calls (turn_id, kind, model, attempt, status, prompt_version_id, latency_ms, tokens_in, "
                "tokens_out, cost_usd) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)",
                [turn.turn_id, kind, os.environ.get("GEMINI_MODEL"), attempt, status, prompt_id, round(seconds * 1000),
                 answer.tokens_in, answer.tokens_out, answer.cost_usd])
    except psycopg.Error as e:
        log.error("Lượt %s không ghi được llm_calls: %s", turn.turn_id, type(e).__name__)
