"""PB-19: kiểm tra kiểu dữ liệu kết quả phân tích. Chạy: python backend/tests/test_analysis.py"""
import json
import re
import sys
from pathlib import Path
from typing import get_args

from pydantic import ValidationError

BACKEND = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND))
from app.analysis import (SCHEMA_FILE, AnalysisResult, ErrorType, RelevanceLabel, check_against_input, json_schema,
                          used_vocab)

samples = json.loads((BACKEND / "tests" / "analysis_samples.json").read_text("utf-8"))
scenario_file = BACKEND / "seed" / "scenarios.json"
scenarios = {s["id"]: s for s in json.loads(scenario_file.read_text("utf-8"))}

# 1. Năm mẫu hợp lệ: đúng schema, không "bịa" so với câu nói, ghi ra đọc lại không mất gì.
assert len(samples["valid"]) == 5
for s in samples["valid"]:
    r = AnalysisResult.model_validate_json(json.dumps(s["output"]))
    sc = scenarios[s["scenario"]]
    assert check_against_input(r, s["turn"], sc["target_vocab"], [m["id"] for m in sc["milestones"]]) == [], s["note"]
    assert r.model_dump() == s["output"], s["note"]
assert {s["output"]["relevance"]["label"] for s in samples["valid"]} == {"relevant", "partially_relevant", "off_topic"}

# 2. Hai mẫu lỗi: bị chặn, và bị chặn đúng chỗ sai.
assert len(samples["invalid"]) == 2
for s in samples["invalid"]:
    try:
        AnalysisResult.model_validate(s["output"])
    except ValidationError as e:
        assert [list(x["loc"]) for x in e.errors()] == [s["error_at"]], s["note"]
    else:
        raise AssertionError(f"không bị chặn: {s['note']}")

# 3. Quá 3 lỗi mỗi lượt cũng bị chặn.
three = samples["valid"][2]["output"]
errors = three["grammar"]["errors"]
assert len(errors) == 3
try:
    AnalysisResult.model_validate({**three, "grammar": {**three["grammar"], "errors": errors + errors[:1]}})
except ValidationError:
    pass
else:
    raise AssertionError("bốn lỗi mà không bị chặn")

# 4. File JSON Schema khớp với model. Đổi model thì chạy: python backend/app/analysis.py
assert json.loads(SCHEMA_FILE.read_text("utf-8")) == json_schema()

# 5. CSDL nhận đúng các mã mà model trả về.
sql = (BACKEND / "db" / "schema.sql").read_text("utf-8")
for name, literal in (("error_type", ErrorType), ("relevance_label", RelevanceLabel)):
    values = re.search(rf"CREATE TYPE {name}\s+AS ENUM \((.*?)\)", sql).group(1)
    assert tuple(re.findall(r"'(\w+)'", values)) == get_args(literal), name

# 6. Từ mục tiêu đã dùng: nhận dạng chia thêm đuôi, không nhận từ khác nghĩa hay từ không có trong câu.
for turn, target, used in (
    ("I have three years of experiences.", ["experience", "team"], ["experience"]),
    ("I like teamwork.", ["team"], []),
    ("I'm checking in, I applied online.", ["apply", "check in", "passport"], ["apply", "check in"]),
    ("Can we reschedule it?", ["schedule", "reschedule"], ["reschedule"]),
    ("It is a part time job.", ["part-time"], ["part-time"]),
    ("I visit my aunt.", ["visited"], []),  # từ mục tiêu là thì quá khứ thì phải nói đúng thì quá khứ
    ("Can I have the bill?", ["bill", "menu", "bill"], ["bill"]),  # danh sách nhập trùng: mỗi từ chỉ tính một lần
):
    assert used_vocab(turn, target) == used, (turn, used_vocab(turn, target))

# 7. Bản tình huống nạp vào CSDL giống bản của ứng dụng (cả hai sinh từ Docs/Tinh_huong_15.md).
app_file = BACKEND.parent / "prototype" / "app" / "assets" / "mock" / "scenarios.json"
if app_file.exists():  # chạy trong container thì chỉ thấy thư mục backend
    assert scenario_file.read_text("utf-8") == app_file.read_text("utf-8")

print("test_analysis OK")
