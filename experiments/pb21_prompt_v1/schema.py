"""Từ PB-19 bản chính thức nằm ở backend/app/analysis.py; file này chỉ nạp lại để
run.py và test_prompts.py dùng chung một nguồn với backend."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend"))
from app.analysis import AnalysisResult, check_against_input, json_schema  # noqa: E402, F401
