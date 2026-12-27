"""PB-19: kiểu dữ liệu kết quả của lời gọi phân tích (Pydantic).

Một nguồn duy nhất: JSON Schema gửi cho LLM (structured output) được sinh từ
chính các model này, nên schema và bước kiểm tra không thể lệch nhau.
analysis_schema.json là bản xuất ra để đọc; đổi model thì chạy lại
`python backend/app/analysis.py`, quên thì backend/tests/test_analysis.py báo.

Những gì tính được bằng code thì không bắt LLM trả: có lỗi hay không
(= errors rỗng), từ mục tiêu còn thiếu (= danh sách - used), độ trôi chảy
(tính từ timestamps của Whisper).
"""
import json
import re
from pathlib import Path
from typing import Literal

from pydantic import BaseModel, Field

SCHEMA_FILE = Path(__file__).with_name("analysis_schema.json")

# Độ trôi chảy (FR-EVAL-05), sinh viên chốt ngày 27/12/2026.
LONG_PAUSE = 1.0  # giây trống giữa hai từ thì tính là một lần ngừng dài
MIN_WORDS = 5  # câu ngắn hơn thì không đo tốc độ: "Yes, please." cho ra con số vô nghĩa

# Hai danh sách này cũng là kiểu enum trong backend/db/schema.sql.
ErrorType = Literal[
    "tense", "article", "sva", "preposition", "word_order", "word_form", "plural", "other"
]
RelevanceLabel = Literal["relevant", "partially_relevant", "off_topic"]


class GrammarError(BaseModel):
    span: str = Field(description="Shortest wrong part, copied exactly from the learner turn")
    correction: str = Field(description="Replacement for span only (minimal edit)")
    type: ErrorType
    needs_context: bool = Field(description="True if correct alone but wrong given the AI line")
    affects_meaning: bool = Field(description="True if the error changes meaning or blocks understanding")
    explanation_vi: str = Field(description="One short friendly sentence in Vietnamese")


class Grammar(BaseModel):
    errors: list[GrammarError] = Field(max_length=3)
    corrected: str = Field(description="Learner turn with only the listed corrections applied")


class Relevance(BaseModel):
    label: RelevanceLabel
    reason_vi: str


class Vocab(BaseModel):
    used: list[str] = Field(description="Target items used, copied exactly as in the target list")


class AnalysisResult(BaseModel):
    grammar: Grammar
    relevance: Relevance
    vocab: Vocab
    milestones_reached: list[str] = Field(description="Ids of milestones completed by this turn")
    praise_vi: str = Field(description="One specific encouraging sentence in Vietnamese")


def json_schema() -> dict:
    """JSON Schema không có $ref/$defs/title, để mọi nhà cung cấp LLM đọc được."""
    schema = AnalysisResult.model_json_schema()
    defs = schema.pop("$defs", {})

    def walk(node):
        if isinstance(node, dict):
            if "$ref" in node:
                return walk(defs[node["$ref"].rsplit("/", 1)[-1]])
            return {k: walk(v) for k, v in node.items() if k != "title"}
        if isinstance(node, list):
            return [walk(x) for x in node]
        return node

    return walk(schema)


def check_against_input(r: AnalysisResult, turn: str, target_vocab: list[str], milestone_ids: list[str]) -> list[str]:
    """Các lỗi 'bịa' mà schema không bắt được: đoạn sai không có trong câu, từ ngoài danh sách..."""
    issues = []
    low = turn.lower()
    for e in r.grammar.errors:
        # So khớp nguyên từ: "visit" không được tính là có trong "visits".
        if not re.search(r"(?<!\w)" + re.escape(e.span.lower()) + r"(?!\w)", low):
            issues.append(f"span không có trong câu: {e.span!r}")
        if e.span.strip().lower() == e.correction.strip().lower():
            issues.append(f"sửa mà không đổi gì: {e.span!r}")
    issues += [f"từ ngoài danh sách: {w!r}" for w in r.vocab.used if w not in target_vocab]
    issues += [f"mốc không tồn tại: {m!r}" for m in r.milestones_reached if m not in milestone_ids]
    return issues


def used_vocab(turn: str, target_vocab: list[str]) -> list[str]:
    """Từ mục tiêu có trong câu, kể cả dạng thêm đuôi (experience → experiences, apply → applied).

    Backend tự so khớp, không lấy vocab.used của LLM: lúc chạy thử prompt, 5 trên 57 câu bị LLM kể ra
    từ không hề có trong câu.
    ponytail: bỏ sót động từ bất quy tắc ("spoke to"). Phương pháp cuối cùng chọn theo số liệu chương 4 (FR-EVAL-04).
    """

    def forms(word: str) -> str:
        stem, endings = word, "|s|es|ed|ing"
        if re.search("[^aeiou]y$", word):
            stem, endings = word[:-1], "y|ies|ied|ying"
        elif word.endswith("e"):
            stem, endings = word[:-1], "e|es|ed|ing"
        return f"{re.escape(stem)}(?:{endings})"

    def used(item: str) -> bool:
        words = map(forms, re.split(r"[\s-]+", item.lower()))
        return bool(re.search(r"(?<!\w)" + r"[\s-]+".join(words) + r"(?!\w)", turn.lower()))

    return [item for item in dict.fromkeys(target_vocab) if used(item)]  # dict.fromkeys: bỏ từ nhập trùng


def fluency(words: list[dict]) -> tuple[int | None, int]:
    """Tốc độ nói (từ/phút, trống nếu không đo được) và số lần ngừng dài, tính từ mốc thời gian từng từ của Whisper.

    Tính từ lúc bắt đầu từ đầu tới lúc hết từ cuối, gồm cả các khoảng ngừng ở giữa; im lặng trước và sau câu nói thì không.
    """
    # Làm tròn tới 0,01 giây vì máy tính trừ 2.3 - 1.3 ra 0.9999...
    # ponytail: Whisper báo khoảng ngừng ngắn hơn thật 0,1–0,35 giây (đo bằng giọng máy). Kiểm lại với giọng thật ở PB-52.
    pauses = sum(round(after["start"] - before["end"], 2) >= LONG_PAUSE for before, after in zip(words, words[1:]))
    if len(words) < MIN_WORDS:
        return None, pauses
    seconds = words[-1]["end"] - words[0]["start"]
    if seconds < 0.02 * len(words):  # Whisper chia thời gian thành nấc 0,02 giây, từ nào cũng phải dài ít nhất một nấc
        return None, pauses  # mốc thời gian hỏng
    return round(len(words) / seconds * 60), pauses


if __name__ == "__main__":
    SCHEMA_FILE.write_text(json.dumps(json_schema(), ensure_ascii=False, indent=2) + "\n", "utf-8", newline="\n")
    print(f"Đã ghi {SCHEMA_FILE}")
