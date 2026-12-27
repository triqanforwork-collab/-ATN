"""Từ PB-26 bản chính thức nằm ở backend/app/prompts.py; file này chỉ nạp lại để
run.py và test_prompts.py thử đúng prompt mà backend đang dùng."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend"))
from app.prompts import (  # noqa: E402, F401
    FEW_SHOT, PROMPT_VERSION, build_analysis_messages, build_roleplay_messages, milestone_plan)
