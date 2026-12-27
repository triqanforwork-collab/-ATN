"""Lớp trung gian LLM: phần còn lại của backend chỉ gọi reply() và analyze(), không biết đang dùng mô hình nào.

Mới có Gemini. PB-27 thêm thử lại và ghi llm_calls; PB-41 thêm GPT và Claude làm dự phòng.
"""
import os

import httpx2
from pydantic import ValidationError

from app.analysis import AnalysisResult, check_against_input, json_schema
from app.prompts import build_analysis_messages, build_roleplay_messages
from app.seed import SCENARIOS

URL = "https://generativelanguage.googleapis.com/v1beta/models/{}:generateContent"


class LlmError(Exception):
    """Không có câu trả lời dùng được. Nơi gọi phải báo lỗi, không bao giờ tự nghĩ ra kết quả thay thế."""


async def reply(http: httpx2.AsyncClient, prompt: str, scenario: dict, history: list[tuple[str, str]], done: set[str]) -> str:
    """Lời đáp của nhân vật AI. history gồm ("ai" | "learner", câu nói), kết thúc bằng câu người học vừa nói."""
    return await _gemini(http, build_roleplay_messages(scenario, history, done, prompt), {})


async def analyze(http: httpx2.AsyncClient, prompt: str, scenario: dict, ai_line: str, turn: str) -> AnalysisResult:
    """Chấm một câu nói. Chỉ trả về kết quả đúng schema và không có chỗ bịa (SRS phụ lục A)."""
    text = await _gemini(
        http, build_analysis_messages(scenario, ai_line, turn, SCENARIOS, system=prompt),
        {"responseMimeType": "application/json", "responseJsonSchema": json_schema()})
    # Hai lỗi dưới đây chỉ ghi chỗ sai, không ghi nội dung: trong đó có câu nói của người học.
    try:
        result = AnalysisResult.model_validate_json(text)
    except ValidationError as e:
        raise LlmError("JSON sai schema: " + ", ".join(".".join(map(str, x["loc"])) or x["type"] for x in e.errors())) from None
    issues = check_against_input(result, turn, scenario["target_vocab"], [m["id"] for m in scenario["milestones"]])
    if issues:
        raise LlmError("kết quả có chỗ bịa: " + ", ".join(issue.split(":")[0] for issue in issues))
    return result


async def _gemini(http: httpx2.AsyncClient, messages: list[dict], config: dict) -> str:
    system, *chat = messages
    body = {
        "systemInstruction": {"parts": [{"text": system["content"]}]},
        "contents": [{"role": "model" if m["role"] == "assistant" else "user", "parts": [{"text": m["content"]}]} for m in chat],
        "generationConfig": config,
    }
    try:
        # Khóa đi trong tiêu đề, không đi trong đường dẫn: đường dẫn hay bị ghi vào log.
        r = await http.post(URL.format(os.environ.get("GEMINI_MODEL")), json=body,
                            headers={"x-goog-api-key": os.environ.get("GEMINI_API_KEY", "")})
    except httpx2.HTTPError as e:  # mất mạng, hết thời gian chờ, khóa sai dạng
        raise LlmError(type(e).__name__) from None  # chỉ ghi tên lỗi: nội dung lỗi "khóa sai dạng" có in cả khóa
    if r.is_error:
        raise LlmError(f"HTTP {r.status_code}: {r.text[:300]}")
    candidate = (r.json().get("candidates") or [{}])[0]
    text = "".join(part.get("text", "") for part in candidate.get("content", {}).get("parts", [])).strip()
    if not text:  # ví dụ câu trả lời bị bộ lọc an toàn của Google chặn
        raise LlmError(f"mô hình không trả lời, finishReason {candidate.get('finishReason')}")
    return text
