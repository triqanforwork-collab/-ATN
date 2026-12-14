"""PB-21: chạy thử prompt v1 với Gemini.

Cần GEMINI_API_KEY và GEMINI_MODEL (biến môi trường hoặc file .env ở gốc repo).
GEMINI_MODEL ghi đúng mã mô hình trong tài liệu Gemini API ngày chạy (khóa phiên bản).

    pip install pydantic openpyxl
    python run.py dev                    # chấm tập dev của file nháp, có few-shot
    python run.py dev --zero-shot        # ablation: bỏ few-shot
    python run.py dev --no-context       # cấu hình "LLM không ngữ cảnh"
    python run.py dev --dry-run          # chỉ in prompt câu đầu, không gọi API
    python run.py chat restaurant_order  # nói thử (gõ phím) với vai AI, xem góp ý từng lượt

Kết quả mỗi lần chạy dev: results/<thời điểm>_<cấu hình>.jsonl (đầu ra thô + nhãn) và bảng tóm tắt.
Chỉ gửi dữ liệu thử nghiệm, không gửi dữ liệu người dùng thật.
"""
import argparse
import json
import os
import statistics
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

from pydantic import ValidationError

from prompts import PROMPT_VERSION, FEW_SHOT, build_analysis_messages, build_roleplay_messages
from schema import AnalysisResult, check_against_input, json_schema

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SCENARIOS = ROOT / "prototype/app/assets/mock/scenarios.json"
DRAFT = ROOT / "Docs/Response_evaluation_samples_300.xlsx"
# Mã tình huống trong file nháp -> mã mới (Docs/Tinh_huong_15.md).
OLD_TO_NEW = {
    "restaurant": "restaurant_order", "hotel": "hotel_checkin", "weekend": "weekend_smalltalk",
    "interview": "job_interview", "luggage": "lost_luggage", "project": "project_meeting",
}
MAX_RETRIES = 2
TIMEOUT_S = 30


def env(name: str) -> str:
    val = os.environ.get(name)
    dotenv = ROOT / ".env"
    if not val and dotenv.exists():
        for line in dotenv.read_text(encoding="utf-8").splitlines():
            if line.startswith(name + "="):
                val = line.split("=", 1)[1].strip()
    if not val:
        sys.exit(f"Thiếu {name}: điền vào file .env ở gốc repo (xem .env.example).")
    return val


def call_gemini(messages: list[dict], schema: dict | None, temperature: float | None) -> tuple[str, dict, float]:
    """Một lần gọi generateContent. Trả về (văn bản, usageMetadata, độ trễ giây)."""
    system = "\n\n".join(m["content"] for m in messages if m["role"] == "system")
    contents = [
        {"role": "model" if m["role"] == "assistant" else "user", "parts": [{"text": m["content"]}]}
        for m in messages if m["role"] != "system"
    ]
    config = {}
    if schema:
        config |= {"responseMimeType": "application/json", "responseJsonSchema": schema}
    if temperature is not None:
        config["temperature"] = temperature
    body = {"systemInstruction": {"parts": [{"text": system}]}, "contents": contents, "generationConfig": config}
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{env('GEMINI_MODEL')}:generateContent"
    req = urllib.request.Request(
        url, data=json.dumps(body).encode(), method="POST",
        headers={"Content-Type": "application/json", "x-goog-api-key": env("GEMINI_API_KEY")},
    )
    t0 = time.perf_counter()
    with urllib.request.urlopen(req, timeout=TIMEOUT_S) as resp:
        data = json.load(resp)
    latency = time.perf_counter() - t0
    text = "".join(p.get("text", "") for p in data["candidates"][0]["content"]["parts"])
    return text, data.get("usageMetadata", {}), latency


def analyze(messages: list[dict], temperature: float | None) -> dict:
    """Gọi phân tích, kiểm tra bằng Pydantic, thử lại tối đa 2 lần. Không bao giờ trả kết quả giả:
    hết lượt thử thì result = None và ghi lỗi."""
    attempts = []
    for _ in range(1 + MAX_RETRIES):
        try:
            text, usage, latency = call_gemini(messages, json_schema(), temperature)
        except (urllib.error.URLError, TimeoutError, KeyError) as e:
            detail = e.read().decode(errors="replace")[:300] if isinstance(e, urllib.error.HTTPError) else ""
            attempts.append({"error": f"{type(e).__name__}: {e} {detail}".strip()})
            if getattr(e, "code", None) == 429:  # quá giới hạn lượt/phút của gói miễn phí: chờ rồi thử lại
                time.sleep(30)
            continue
        try:
            result = AnalysisResult.model_validate_json(text)
            attempts.append({"raw": text, "usage": usage, "latency": latency})
            return {"result": result, "attempts": attempts}
        except ValidationError as e:
            attempts.append({"raw": text, "usage": usage, "latency": latency, "error": str(e)[:500]})
    return {"result": None, "attempts": attempts}


def load_scenarios() -> dict:
    return {s["id"]: s for s in json.loads(SCENARIOS.read_text(encoding="utf-8"))}


def load_dev_rows() -> list[dict]:
    import openpyxl

    ws = openpyxl.load_workbook(DRAFT, read_only=True, data_only=True)["Du lieu"]
    rows = list(ws.iter_rows(values_only=True))
    head = rows[0]
    skip = {ex["id"] for ex in FEW_SHOT}
    out = []
    for r in rows[1:]:
        d = dict(zip(head, r))
        if d["Tập"] == "dev" and d["ID"] not in skip:
            out.append(d)
    return out


def run_dev(args) -> None:
    scenarios = load_scenarios()
    rows = load_dev_rows()
    if args.limit:
        rows = rows[: args.limit]
    config = ("zero" if args.zero_shot else "few") + "shot_" + ("noctx" if args.no_context else "ctx")
    build = lambda d: build_analysis_messages(
        scenarios[OLD_TO_NEW[d["Mã tình huống"]]], d["Câu AI hỏi"], d["Câu trả lời của người học"],
        scenarios, few_shot=not args.zero_shot, with_context=not args.no_context)
    if args.dry_run:
        for m in build(rows[0]):
            print(f"===== {m['role']} =====\n{m['content']}\n")
        print("===== JSON Schema =====\n" + json.dumps(json_schema(), indent=2))
        return

    model = env("GEMINI_MODEL")
    out_dir = HERE / "results"
    out_dir.mkdir(exist_ok=True)
    out_path = out_dir / f"{datetime.now():%Y%m%d_%H%M}_{model}_{PROMPT_VERSION}_{config}.jsonl"
    stats = {"n": 0, "valid": 0, "json_err": 0, "http_err": 0, "issues": 0, "has_err_ok": 0, "rel_ok": 0, "type_ok": 0, "type_n": 0}
    latencies, tok_in, tok_out = [], 0, 0
    with out_path.open("w", encoding="utf-8") as f:
        for d in rows:
            sc = scenarios[OLD_TO_NEW[d["Mã tình huống"]]]
            turn = d["Câu trả lời của người học"]
            res = analyze(build(d), args.temperature)
            r = res["result"]
            stats["n"] += 1
            for a in res["attempts"]:
                stats["json_err"] += "raw" in a and "error" in a
                stats["http_err"] += "raw" not in a
                if "latency" in a:
                    latencies.append(a["latency"])
                    tok_in += a["usage"].get("promptTokenCount", 0)
                    tok_out += a["usage"].get("candidatesTokenCount", 0)
            issues = []
            if r:
                stats["valid"] += 1
                issues = check_against_input(r, turn, sc["target_vocab"], [m["id"] for m in sc["milestones"]])
                stats["issues"] += bool(issues)
                gold_err = d["Có lỗi ngữ pháp?"] == "có"
                stats["has_err_ok"] += gold_err == bool(r.grammar.errors)
                stats["rel_ok"] += d["Mức độ phù hợp"] == r.relevance.label
                if gold_err and r.grammar.errors:
                    stats["type_n"] += 1
                    stats["type_ok"] += d["Lỗi 1 – loại"] in {e.type for e in r.grammar.errors}
            f.write(json.dumps({
                "id": d["ID"], "scenario": sc["id"], "ai_line": d["Câu AI hỏi"], "turn": turn,
                "gold": {k: d[k] for k in ("Có lỗi ngữ pháp?", "Lỗi 1 – đoạn sai", "Lỗi 1 – sửa thành",
                                            "Lỗi 1 – loại", "Mức độ phù hợp", "Từ mục tiêu đã dùng")},
                "pred": r.model_dump() if r else None, "issues": issues, "attempts": res["attempts"],
            }, ensure_ascii=False) + "\n")
            print(f"{d['ID']}: {'OK' if r else 'LỖI'}{' (' + '; '.join(issues) + ')' if issues else ''}", file=sys.stderr)

    n, v = stats["n"], max(stats["valid"], 1)
    q = statistics.quantiles(latencies, n=20) if len(latencies) >= 2 else [0] * 19
    print(f"\nMô hình {model} · prompt {PROMPT_VERSION} · {config} · {datetime.now():%d/%m/%Y %H:%M}")
    print(f"Số câu dev: {n}")
    print(f"JSON hợp lệ (sau thử lại): {stats['valid']}/{n}; số lần trả JSON sai: {stats['json_err']}; "
          f"lỗi mạng/quá giới hạn (đã thử lại): {stats['http_err']}")
    print(f"Câu có chỗ bịa (span/từ/mốc không có trong đầu vào): {stats['issues']}/{v}")
    print(f"Phát hiện có/không lỗi đúng nhãn: {stats['has_err_ok']}/{v}")
    print(f"Mức độ phù hợp đúng nhãn: {stats['rel_ok']}/{v}")
    print(f"Loại lỗi 1 có trong dự đoán (câu có lỗi, mô hình báo lỗi): {stats['type_ok']}/{stats['type_n']}")
    print(f"Độ trễ p50/p95: {statistics.median(latencies) if latencies else 0:.2f}s / {q[18]:.2f}s; "
          f"token vào/ra: {tok_in}/{tok_out}")
    print(f"Chi tiết: {out_path.relative_to(ROOT)}")
    print("Lưu ý: nhãn từ vựng mục tiêu trong file nháp theo danh sách từ cũ, cần gán lại theo Docs/Tinh_huong_15.md.")


def run_chat(args) -> None:
    scenarios = load_scenarios()
    sc = scenarios[args.scenario]
    history, done = [("ai", sc["opening_line"])], set()
    print(f"[{sc['title_vi']} · {sc['level']}] Gõ câu trả lời, Enter trống để thoát.\n")
    print(f"{sc['ai_role']}: {sc['opening_line']}")
    while True:
        turn = input("Bạn: ").strip()
        if not turn:
            return
        ai_line = history[-1][1]
        history.append(("learner", turn))
        # Backend sẽ gọi song song 2 lời gọi; ở đây gọi lần lượt cho đơn giản.
        res = analyze(build_analysis_messages(sc, ai_line, turn, scenarios), args.temperature)
        r = res["result"]
        if r:
            done |= set(r.milestones_reached) & {m["id"] for m in sc["milestones"]}
            for e in r.grammar.errors:
                print(f"  · [{e.type}] {e.span} → {e.correction}: {e.explanation_vi}")
            print(f"  · Phù hợp: {r.relevance.label}; từ mục tiêu: {r.vocab.used}; mốc: {sorted(done)}")
            print(f"  · {r.praise_vi}")
        else:
            print(f"  · Không chấm được lượt này: {res['attempts'][-1].get('error')}")
        reply, _, latency = call_gemini(build_roleplay_messages(sc, history, done), None, args.temperature)
        reply = reply.strip()
        history.append(("ai", reply))
        print(f"{sc['ai_role']}: {reply}  ({latency:.1f}s)")


def main() -> None:
    p = argparse.ArgumentParser(description="Chạy thử prompt v1 (PB-21)")
    sub = p.add_subparsers(dest="cmd", required=True)
    d = sub.add_parser("dev")
    d.add_argument("--zero-shot", action="store_true")
    d.add_argument("--no-context", action="store_true")
    d.add_argument("--dry-run", action="store_true")
    d.add_argument("--limit", type=int, default=0)
    c = sub.add_parser("chat")
    c.add_argument("scenario")
    for sp in (d, c):
        sp.add_argument("--temperature", type=float, default=None, help="bỏ trống = mặc định của mô hình")
    args = p.parse_args()
    run_dev(args) if args.cmd == "dev" else run_chat(args)


if __name__ == "__main__":
    main()
