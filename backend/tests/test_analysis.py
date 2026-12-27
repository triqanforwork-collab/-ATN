"""PB-19, PB-28: kiểm tra kiểu dữ liệu kết quả phân tích, từ mục tiêu và độ trôi chảy. Chạy: python backend/tests/test_analysis.py"""
import json
import re
import sys
from pathlib import Path
from typing import get_args

from pydantic import ValidationError

BACKEND = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND))
from app.analysis import (SCHEMA_FILE, AnalysisResult, ErrorType, RelevanceLabel, check_against_input, fluency, json_schema,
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



# 8. Độ trôi chảy, năm mẫu tính tay (FR-EVAL-05). Mỗi từ là một cặp (lúc bắt đầu, lúc kết thúc) tính bằng giây.
def measure(*times: tuple[float, float]) -> tuple[int | None, int]:
    return fluency([{"word": "x", "start": start, "end": end} for start, end in times])


# Mẫu 1 (TC-EVAL-05): 12 từ nói liền trong 6 giây. 12 / 6 x 60 = 120.
assert measure(*[(i / 2, i / 2 + 0.5) for i in range(12)]) == (120, 0)
# Mẫu 2 (TC-EVAL-05): 3 từ, ngừng 3 giây, 3 từ, tổng cộng 6 giây. 6 / 6 x 60 = 60, ngừng dài 1 lần.
assert measure((0, 0.5), (0.5, 1), (1, 1.5), (4.5, 5), (5, 5.5), (5.5, 6)) == (60, 1)
# Mẫu 3: Whisper trả về cho "Yes, I have reservation for two people. At 7.", giọng máy có ngừng 1,5 giây.
# 9 từ từ 0,10 tới 4,80 là 4,70 giây. 9 / 4,70 x 60 = 114,9. Khoảng trống 4,28 - 2,94 = 1,34 giây.
assert measure((0.1, 0.66), (0.66, 1), (1, 1.22), (1.22, 1.6), (1.6, 2.08), (2.08, 2.3), (2.3, 2.94),
               (4.28, 4.48), (4.48, 4.8)) == (115, 1)
# Mẫu 4: Whisper trả về cho một câu giọng máy 23 từ, từ 0,02 tới 12,54. 23 / 12,52 x 60 = 110,2.
# Bốn khoảng trống 0,48 / 0,84 / 1,18 / 1,88 giây: hai khoảng sau mới là ngừng dài.
assert measure((0.02, 0.22), (0.22, 0.36), (0.36, 0.78), (0.78, 1.16), (1.16, 1.44), (1.44, 1.68), (1.68, 2.24), (2.24, 2.7),
               (2.7, 2.88), (2.88, 3.6), (4.08, 4.4), (4.4, 4.62), (4.62, 5.26), (6.1, 6.36), (6.36, 6.54), (6.54, 7.12),
               (8.3, 8.5), (8.5, 8.78), (8.78, 9.22), (11.1, 11.26), (11.26, 11.44), (11.44, 11.76), (11.76, 12.54)) == (110, 2)
# Mẫu 5: im lặng 1 giây rồi mới nói thì không tính giây đó. 5 từ từ 1,0 tới 4,2: 5 / 3,2 x 60 = 93,75.
# Khoảng trống đúng 1,00 giây là ngừng dài (máy tính trừ 2.3 - 1.3 ra 0.9999...), 0,98 giây thì chưa.
assert 2.3 - 1.3 < 1 and measure((1, 1.3), (2.3, 2.5), (3.48, 3.7), (3.7, 4), (4, 4.2)) == (94, 1)

# Dưới 5 từ thì để trống tốc độ, vẫn đếm ngừng dài. Mốc thời gian hỏng (mọi từ dồn vào một chỗ) cũng để trống.
assert measure((0, 0.5), (2, 2.5), (2.5, 3), (3, 3.5)) == (None, 1)
assert measure(*[(1.0, 1.0)] * 40) == measure(*[(1.0, 1.0)] * 39, (1.0, 1.02)) == (None, 0)
assert measure() == (None, 0)

print("test_analysis OK")
