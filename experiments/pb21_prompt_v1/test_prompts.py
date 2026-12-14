"""Kiểm tra prompt v1 không cần API: python test_prompts.py"""
import json

import run
from prompts import FEW_SHOT, build_analysis_messages, build_roleplay_messages, milestone_plan
from schema import AnalysisResult, check_against_input, json_schema

scenarios = run.load_scenarios()

# 1. Ví dụ few-shot phải đúng schema và không "bịa" so với đầu vào của chính nó.
for ex in FEW_SHOT:
    sc = scenarios[ex["scenario"]]
    r = AnalysisResult.model_validate(ex["output"])
    assert not check_against_input(r, ex["turn"], sc["target_vocab"], [m["id"] for m in sc["milestones"]]), ex["id"]

# 2. Schema gửi đi không còn $ref (một số nhà cung cấp không đọc được).
assert "$ref" not in json.dumps(json_schema())

# 3. Bắt được span bịa và từ ngoài danh sách.
bad = AnalysisResult.model_validate({**FEW_SHOT[0]["output"], "vocab": {"used": ["pizza"]}})
assert len(check_against_input(bad, "I visits the museum.", ["visited"], ["m1"])) == 2
same = AnalysisResult.model_validate({**FEW_SHOT[0]["output"], "grammar": {"errors": [{**FEW_SHOT[0]["output"]["grammar"]["errors"][0], "correction": "visit"}], "corrected": "x"}})
assert check_against_input(same, "I visit the museum.", ["visited"], ["m1"]) == ["sửa mà không đổi gì: 'visit'"]

# 4. Prompt nhập vai: mốc đầu chưa xong là NEXT; xong hết thì bảo kết thúc.
sc = scenarios["restaurant_order"]
assert "[NEXT] Trả lời về việc đặt bàn" in milestone_plan(sc, set())
assert "close the conversation" in milestone_plan(sc, {m["id"] for m in sc["milestones"]})
msgs = build_roleplay_messages(sc, [("ai", sc["opening_line"]), ("learner", "Yes, for two.")], set())
assert msgs[-1]["content"] == "<learner_turn>\nYes, for two.\n</learner_turn>" and "£12" in msgs[0]["content"]

# 5. Zero-shot chỉ có system + câu hỏi; few-shot thêm 3 cặp ví dụ.
assert len(build_analysis_messages(sc, "Hi", "Hello", scenarios, few_shot=False)) == 2
assert len(build_analysis_messages(sc, "Hi", "Hello", scenarios)) == 8

# 6. Thử lại khi JSON sai, hết lượt thì trả None (không bao giờ kết quả giả).
good = json.dumps(FEW_SHOT[1]["output"])
replies = iter(["{not json", good])
run.call_gemini = lambda *a: (next(replies), {}, 0.1)
out = run.analyze([], None)
assert out["result"] is not None and len(out["attempts"]) == 2
run.call_gemini = lambda *a: ('{"grammar": {}}', {}, 0.1)
out = run.analyze([], None)
assert out["result"] is None and len(out["attempts"]) == 1 + run.MAX_RETRIES

# 7. Tập dev đọc được, đã loại câu few-shot, mã tình huống đều đổi được.
rows = run.load_dev_rows()
assert len(rows) == 57 and not {ex["id"] for ex in FEW_SHOT} & {d["ID"] for d in rows}
assert all(d["Mã tình huống"] in run.OLD_TO_NEW for d in rows)
print("test_prompts OK")
