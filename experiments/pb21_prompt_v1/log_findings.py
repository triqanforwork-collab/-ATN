"""PB-21: chuyển kết quả một lần chạy (results/*.jsonl) thành các dòng cho tab
"Thử nghiệm prompt" của Google Sheet tiến độ: 1 dòng tổng kết + 1 dòng cho mỗi chỗ sai.

    python log_findings.py results/<file>.jsonl [...] > rows.csv
Mở rows.csv, dán vào cuối tab (cùng thứ tự cột HEADER). Ba cột Nguyên nhân / Hướng xử lý /
Trạng thái do người duyệt điền.
"""
import csv
import json
import statistics
import sys
from pathlib import Path

HEADER = ["Mã lần chạy", "Ngày", "Prompt", "Mô hình", "Cấu hình", "Loại dòng", "Mã câu", "Tình huống",
          "Câu AI hỏi", "Câu người học", "Tiêu chí", "Nhãn đúng", "Mô hình trả", "Mô tả",
          "Nguyên nhân / nhận xét", "Hướng xử lý", "Trạng thái", "File kết quả"]
CONFIG_VI = {"fewshot_ctx": "few-shot, có ngữ cảnh", "zeroshot_ctx": "zero-shot, có ngữ cảnh",
             "fewshot_noctx": "few-shot, không ngữ cảnh", "zeroshot_noctx": "zero-shot, không ngữ cảnh"}


def errs(errors):
    return "; ".join(f"{e['span']} → {e['correction']} ({e['type']})" for e in errors) or "không lỗi"


def rows_for(path: Path) -> list[list]:
    day, hm, model, version, *cfg = path.stem.split("_")
    run_id, cfg = f"{day}_{hm}", "_".join(cfg)
    base = [run_id, f"{day[6:]}/{day[4:6]}/{day[:4]}", version, model, CONFIG_VI.get(cfg, cfg)]
    file = path.as_posix().split("experiments/")[-1] if "experiments/" in path.as_posix() else path.name
    found, lat, n, valid, err_ok, rel_ok, json_bad, http_bad = [], [], 0, 0, 0, 0, 0, 0
    for line in path.read_text(encoding="utf-8").splitlines():
        d = json.loads(line)
        g, p = d["gold"], d["pred"]
        n += 1
        json_bad += sum("raw" in a and "error" in a for a in d["attempts"])
        http_bad += sum("raw" not in a for a in d["attempts"])
        lat += [a["latency"] for a in d["attempts"] if "latency" in a]
        ctx = ["Lỗi", d["id"], d["scenario"], d["ai_line"], d["turn"]]
        if not p:
            found.append(ctx + ["JSON / gọi API", "", "", d["attempts"][-1].get("error", "")[:300]])
            continue
        valid += 1
        gold_has = g["Có lỗi ngữ pháp?"] == "có"
        gold_err = f"{g['Lỗi 1 – đoạn sai']} → {g['Lỗi 1 – sửa thành']} ({g['Lỗi 1 – loại']})" if gold_has else "không lỗi"
        pred_err = errs(p["grammar"]["errors"])
        if gold_has != bool(p["grammar"]["errors"]):
            found.append(ctx + ["Ngữ pháp – phát hiện", gold_err, pred_err,
                                "Báo lỗi ở câu đúng" if not gold_has else "Bỏ sót lỗi"])
        else:
            err_ok += 1
            if gold_has and g["Lỗi 1 – loại"] not in {e["type"] for e in p["grammar"]["errors"]}:
                found.append(ctx + ["Ngữ pháp – loại lỗi", gold_err, pred_err, "Phát hiện đúng nhưng khác loại lỗi"])
        if g["Mức độ phù hợp"] == p["relevance"]["label"]:
            rel_ok += 1
        else:
            found.append(ctx + ["Mức độ phù hợp", g["Mức độ phù hợp"], p["relevance"]["label"], p["relevance"]["reason_vi"]])
        for issue in d.get("issues", []):
            found.append(ctx + ["Bịa so với đầu vào", "", pred_err, issue])
    p95 = statistics.quantiles(lat, n=20)[18] if len(lat) >= 2 else 0
    summary = (f"{n} câu dev; JSON hợp lệ {valid}/{n} (trả JSON sai {json_bad} lần, lỗi mạng/429 {http_bad} lần); "
               f"có/không lỗi đúng {err_ok}/{valid}; mức độ phù hợp đúng {rel_ok}/{valid}; "
               f"p50/p95 {statistics.median(lat) if lat else 0:.2f}/{p95:.2f} s")
    out = [base + ["Tổng kết", "", "", "", "", "Tất cả", "", "", summary, "", "", "", file]]
    out += [base + r + ["", "", "Mới", file] for r in found]
    return out


if __name__ == "__main__":
    w = csv.writer(sys.stdout)
    w.writerow(HEADER)
    for arg in sys.argv[1:]:
        w.writerows(rows_for(Path(arg)))
