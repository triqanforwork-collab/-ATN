"""Nội dung có sẵn của CSDL: 15 tình huống (PB-20) và hai prompt (PB-21)."""
import json
from pathlib import Path

from psycopg import AsyncConnection
from psycopg.types.json import Jsonb

from app.prompts import ANALYSIS_SYSTEM, PROMPT_VERSION, ROLEPLAY_SYSTEM

# Sinh từ Docs/Tinh_huong_15.md bằng experiments/pb20_scenarios/md2json.py, không sửa tay.
SCENARIO_FILE = Path(__file__).resolve().parent.parent / "seed" / "scenarios.json"
SCENARIOS = {s["id"]: s for s in json.loads(SCENARIO_FILE.read_text("utf-8"))}


async def seed(db: AsyncConnection) -> None:
    """Chạy mỗi lần máy chủ bật. Chỉ thêm thứ còn thiếu, không đè lên nội dung quản trị viên đã sửa."""
    columns = ("id, title_vi, title_en, level, goal, description_vi, ai_role, user_role, opening_line, "
               "target_vocab, milestones, common_error_types, ai_facts")
    await db.execute(
        f"INSERT INTO scenarios ({columns}) SELECT {columns} FROM jsonb_populate_recordset(NULL::scenarios, %s) "
        "ON CONFLICT DO NOTHING", [Jsonb(list(SCENARIOS.values()))])
    await db.execute(
        "INSERT INTO prompt_versions (kind, version, content, note, is_active) VALUES "
        "('roleplay', 1, %(roleplay)s, %(note)s, true), ('analysis', 1, %(analysis)s, %(note)s, true) "
        "ON CONFLICT DO NOTHING",
        {"roleplay": ROLEPLAY_SYSTEM, "analysis": ANALYSIS_SYSTEM, "note": f"Bản nạp sẵn, prompt {PROMPT_VERSION}"})
