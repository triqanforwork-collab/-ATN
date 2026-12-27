"""PB-68: kiểm tra nội dung từ vựng, ngữ pháp của lộ trình ôn tập rồi nạp vào app.

Bản gốc là Google Sheet "Nội dung lộ trình ôn tập WeeSay" (TL-15). Sửa nội dung ở Sheet,
tải tab vừa sửa ra CSV (Tệp > Tải xuống > CSV), ghi đè lên:
    backend/seed/bai_tu_vung.csv        (tab "Bài từ vựng")
    backend/seed/tu_vung.csv            (tab "Từ vựng")
    backend/seed/chu_diem_ngu_phap.csv  (tab "Chủ điểm ngữ pháp")
    backend/seed/vi_du_ngu_phap.csv     (tab "Ví dụ ngữ pháp")
rồi chạy từ thư mục gốc của repo:
    python backend/import_learning.py
Có lỗi thì in ra từng dòng sai và không ghi gì. Kiểm tra chính script: thêm --selftest.

Hiện ghi vào learning_path.json của prototype (từ vựng và ngữ pháp, IPA giữ nguyên).
Khi có backend thì thêm bước ghi vào bảng learning_items, dùng lại các hàm check và build.
"""
import csv
import json
import re
import sys
from pathlib import Path
from typing import get_args

from app.analysis import ErrorType

ROOT = Path(__file__).resolve().parent.parent
SEED = ROOT / "backend" / "seed"
APP_JSON = ROOT / "prototype" / "app" / "assets" / "mock" / "learning_path.json"

LEVELS = ["A1", "A2", "B1", "B2"]
# Phải khớp Labels.partsOfSpeech trong app.
POS = {"noun", "verb", "adjective", "adverb", "preposition", "number", "interjection", "phrase"}
LESSON_COLS = ["Mã bài", "Cấp độ", "Tên bài", "Biểu tượng", "Trạng thái"]
WORD_COLS = ["Mã bài", "Từ", "Phiên âm", "Từ loại", "Nghĩa", "Câu ví dụ", "Nghĩa câu ví dụ"]
ACCEPT = "Cách viết chấp nhận khi nói"
SIZE = range(15, 21)  # FR-LRN-02: mỗi bài 15–20 từ

GRAMMAR_LEVELS = {"A1": "Cơ bản", "A2": "Sơ cấp", "B1": "Tiền trung cấp",
                  "B2": "Trung cấp", "C1": "Cao cấp", "C2": "Thành thạo"}
TOPIC_COLS = ["Mã chủ điểm", "Cấp độ", "Tên chủ điểm", "Tóm tắt", "Trạng thái"]
ERROR_COL = "Loại lỗi liên quan"  # được để trống
EXAMPLE_COLS = ["Mã chủ điểm", "Câu tiếng Anh", "Nghĩa tiếng Việt"]
MIN_TOPICS = 8  # FR-LRN-09: mỗi cấp tối thiểu 8 chủ điểm
MIN_EXAMPLES = 2


def read(path: Path) -> list[dict]:
    with path.open(encoding="utf-8-sig", newline="") as f:
        return [{k: (v or "").strip() for k, v in row.items() if k} for row in csv.DictReader(f)]


def check_items(tab: str, rows: list[dict], cols: list[str], levels) -> tuple[list[str], dict]:
    """Kiểm tra chung cho bài từ vựng và chủ điểm ngữ pháp. Trả về (lỗi, dòng theo mã)."""
    errors, by_id, key = [], {}, cols[0]
    for n, row in enumerate(rows, 2):
        at = f"{tab}, dòng {n}"
        errors += [f"{at}: thiếu {c}" for c in cols if not row.get(c)]
        if row.get("Cấp độ") not in levels:
            errors.append(f"{at}: cấp độ lạ {row.get('Cấp độ')!r}")
        if row.get("Trạng thái") not in ("Đang dùng", "Ngừng dùng"):
            errors.append(f"{at}: trạng thái lạ {row.get('Trạng thái')!r}")
        if row.get(key) in by_id:
            errors.append(f"{at}: trùng {key.lower()} {row[key]}")
        by_id[row.get(key)] = row
    return errors, by_id


def check(lessons: list[dict], words: list[dict]) -> list[str]:
    """Trả về danh sách lỗi; số dòng là số dòng trên Sheet (dòng 1 là tiêu đề)."""
    errors, by_id = check_items("Bài từ vựng", lessons, LESSON_COLS, LEVELS)
    seen, meanings, count = {}, {}, {}
    for n, row in enumerate(words, 2):
        at = f"Từ vựng, dòng {n} ({row.get('Từ')})"
        errors += [f"{at}: thiếu {c}" for c in WORD_COLS if not row.get(c)]
        lesson = by_id.get(row.get("Mã bài"))
        if lesson is None:
            errors.append(f"{at}: không có bài {row.get('Mã bài')!r}")
            continue
        count[row["Mã bài"]] = count.get(row["Mã bài"], 0) + 1
        word = row.get("Từ", "").lower()
        if row.get("Từ loại") not in POS:
            errors.append(f"{at}: từ loại lạ {row.get('Từ loại')!r}")
        if not re.fullmatch(r"/[^/]+/", row.get("Phiên âm", "")):
            errors.append(f"{at}: phiên âm phải có dạng /…/")
        # App tô đậm từ trong câu ví dụ, tìm từ đầu một chữ (vocab_step_screens.dart).
        if not re.search(r"\b" + re.escape(word), row.get("Câu ví dụ", "").lower()):
            errors.append(f"{at}: câu ví dụ không chứa từ")
        first = seen.setdefault((lesson.get("Cấp độ"), word), n)
        if first != n:
            errors.append(f"{at}: trùng với dòng {first} trong cùng cấp độ")
        # Nghĩa là đáp án trắc nghiệm nên trong một bài không được trùng.
        same = meanings.setdefault((row["Mã bài"], row.get("Nghĩa", "").lower()), n)
        if same != n:
            errors.append(f"{at}: trùng nghĩa với dòng {same} trong cùng bài")

    for lesson_id, row in by_id.items():
        if row.get("Trạng thái") == "Đang dùng" and count.get(lesson_id, 0) not in SIZE:
            errors.append(f"Bài {lesson_id}: có {count.get(lesson_id, 0)} từ, cần 15–20")
    return errors


def build(lessons: list[dict], words: list[dict]) -> list[dict]:
    """Sinh vocab_lessons theo cấp độ rồi theo thứ tự dòng; bỏ bài đã ngừng dùng."""
    out = []
    for row in sorted(lessons, key=lambda r: LEVELS.index(r["Cấp độ"])):
        if row["Trạng thái"] != "Đang dùng":
            continue
        items = []
        for w in words:
            if w["Mã bài"] != row["Mã bài"]:
                continue
            item = {
                "word": w["Từ"], "ipa": w["Phiên âm"], "pos": w["Từ loại"],
                "meaning_vi": w["Nghĩa"], "example": w["Câu ví dụ"],
                "example_vi": w["Nghĩa câu ví dụ"],
            }
            accept = [a.strip() for a in w.get(ACCEPT, "").split(";") if a.strip()]
            if accept:
                item["accept"] = accept
            items.append(item)
        out.append({"id": row["Mã bài"], "level": row["Cấp độ"], "title_vi": row["Tên bài"],
                    "icon": row["Biểu tượng"], "words": items})
    return out


def check_grammar(topics: list[dict], examples: list[dict]) -> list[str]:
    errors, by_id = check_items("Chủ điểm ngữ pháp", topics, TOPIC_COLS, GRAMMAR_LEVELS)
    for n, row in enumerate(topics, 2):
        if row.get(ERROR_COL) and row[ERROR_COL] not in get_args(ErrorType):
            errors.append(f"Chủ điểm ngữ pháp, dòng {n}: loại lỗi lạ {row[ERROR_COL]!r}")
    count = {}
    for n, row in enumerate(examples, 2):
        at, topic_id = f"Ví dụ ngữ pháp, dòng {n}", row.get("Mã chủ điểm")
        errors += [f"{at}: thiếu {c}" for c in EXAMPLE_COLS if not row.get(c)]
        if topic_id not in by_id:
            errors.append(f"{at}: không có chủ điểm {topic_id!r}")
        count[topic_id] = count.get(topic_id, 0) + 1
    used = [row for row in by_id.values() if row.get("Trạng thái") == "Đang dùng"]
    for row in used:
        if (n := count.get(row["Mã chủ điểm"], 0)) < MIN_EXAMPLES:
            errors.append(f"Chủ điểm {row['Mã chủ điểm']}: có {n} câu ví dụ, cần ít nhất {MIN_EXAMPLES}")
    for level in GRAMMAR_LEVELS:
        if (n := sum(row.get("Cấp độ") == level for row in used)) < MIN_TOPICS:
            errors.append(f"Cấp {level}: có {n} chủ điểm, cần ít nhất {MIN_TOPICS}")
    return errors


def build_grammar(topics: list[dict], examples: list[dict]) -> list[dict]:
    """Sinh grammar_levels; trong một cấp độ giữ thứ tự dòng, bỏ chủ điểm đã ngừng dùng."""
    return [{"level": level, "name_vi": name, "topics": [{
        "id": t["Mã chủ điểm"], "title_vi": t["Tên chủ điểm"],
        "error_type": t.get(ERROR_COL) or None, "summary_vi": t["Tóm tắt"],
        "examples": [{"en": e["Câu tiếng Anh"], "vi": e["Nghĩa tiếng Việt"]}
                     for e in examples if e["Mã chủ điểm"] == t["Mã chủ điểm"]],
    } for t in topics if t["Cấp độ"] == level and t["Trạng thái"] == "Đang dùng"]}
        for level, name in GRAMMAR_LEVELS.items()]


def selftest() -> None:
    def lesson(**kw):
        return dict(zip(LESSON_COLS, ["v_a1_x", "A1", "Bài thử", "home", "Đang dùng"])) | kw

    def rows(n=15, lesson_id="v_a1_x"):
        # w01x, w02x… để không từ nào là phần đầu của từ khác.
        return [dict(zip(WORD_COLS, [lesson_id, f"w{i:02}x", "/w/", "noun", f"nghĩa {i}",
                                     f"A w{i:02}x here.", "Câu."])) for i in range(n)]

    def fails(text, lessons, words):
        found = check(lessons, words)
        assert any(text in e for e in found), (text, found)

    assert check([lesson()], rows()) == []
    assert check([lesson()], rows(20)) == []
    fails("có 14 từ", [lesson()], rows(14))
    fails("có 21 từ", [lesson()], rows(21))
    fails("trùng mã bài", [lesson(), lesson()], rows())
    fails("cấp độ lạ", [lesson(**{"Cấp độ": "C1"})], rows())
    fails("không có bài", [lesson()], rows() + rows(1, "v_a1_y"))
    for col, bad, text in [("Nghĩa câu ví dụ", "", "thiếu Nghĩa câu ví dụ"), ("Từ loại", "n.", "từ loại lạ"),
                           ("Phiên âm", "w", "phiên âm"), ("Câu ví dụ", "Nothing.", "không chứa từ"),
                           ("Từ", "W01x", "trùng với dòng 3"), ("Nghĩa", "nghĩa 1", "trùng nghĩa với dòng 3")]:
        words = rows()
        words[5][col] = bad
        fails(text, [lesson()], words)

    # Bài ngừng dùng thì bỏ qua; bài A1 đứng trước A2 dù nằm dưới trên Sheet.
    lessons = [lesson(**{"Mã bài": "v_a2_x", "Cấp độ": "A2"}), lesson(),
               lesson(**{"Mã bài": "v_a1_old", "Trạng thái": "Ngừng dùng"})]
    words = rows() + rows(lesson_id="v_a2_x")
    words[0][ACCEPT] = "20; twenty ;"
    assert check(lessons, words) == []
    built = build(lessons, words)
    assert [x["id"] for x in built] == ["v_a1_x", "v_a2_x"]
    assert built[0]["words"][0]["accept"] == ["20", "twenty"]
    assert "accept" not in built[0]["words"][1]

    # Ngữ pháp: 6 cấp, mỗi cấp 8 chủ điểm, mỗi chủ điểm 2 ví dụ.
    def topic(level="A1", n=0, **kw):
        return dict(zip(TOPIC_COLS, [f"g_{level.lower()}_{n}", level, f"Chủ điểm {n}", "Tóm tắt.", "Đang dùng"])) | {
            ERROR_COL: ""} | kw

    def grammar():
        topics = [topic(lv, n) for lv in GRAMMAR_LEVELS for n in range(8)]
        return topics, [dict(zip(EXAMPLE_COLS, [t["Mã chủ điểm"], f"Example {n}.", "Câu."])) for t in topics for n in range(2)]

    def grammar_fails(text, topics, examples):
        found = check_grammar(topics, examples)
        assert any(text in e for e in found), (text, found)

    assert check_grammar(*grammar()) == []
    for col, bad, text in [("Cấp độ", "D1", "cấp độ lạ"), ("Trạng thái", "", "trạng thái lạ"), ("Tóm tắt", "", "thiếu Tóm tắt"),
                           (ERROR_COL, "verb", "loại lỗi lạ"), ("Mã chủ điểm", "g_a1_1", "trùng mã chủ điểm")]:
        topics, examples = grammar()
        topics[0][col] = bad
        grammar_fails(text, topics, examples)
    topics, examples = grammar()
    grammar_fails("có 1 câu ví dụ", topics, examples[1:])
    grammar_fails("không có chủ điểm", topics, examples + [dict(zip(EXAMPLE_COLS, ["g_a1_old", "Hi.", "Chào."]))])
    grammar_fails("dòng 2: thiếu Nghĩa tiếng Việt", topics, [examples[0] | {"Nghĩa tiếng Việt": ""}] + examples[1:])
    topics[0]["Trạng thái"] = "Ngừng dùng"
    grammar_fails("Cấp A1: có 7 chủ điểm", topics, examples)

    # Dòng thêm ở cuối Sheet vẫn vào đúng cấp; chủ điểm ngừng dùng bị bỏ; loại lỗi trống thành null.
    late = topic("A1", 9, **{ERROR_COL: "tense"})
    built = build_grammar(topics + [late], examples + [
        {"Mã chủ điểm": "g_a1_9", "Câu tiếng Anh": "I am here.", "Nghĩa tiếng Việt": "Tôi ở đây."}])
    assert [x["level"] for x in built] == list(GRAMMAR_LEVELS)
    assert [t["id"] for t in built[0]["topics"]] == [f"g_a1_{n}" for n in range(1, 8)] + ["g_a1_9"]
    assert built[0]["topics"][0]["error_type"] is None
    assert built[0]["topics"][-1] == {"id": "g_a1_9", "title_vi": "Chủ điểm 9", "error_type": "tense", "summary_vi": "Tóm tắt.",
                                      "examples": [{"en": "I am here.", "vi": "Tôi ở đây."}]}
    print("selftest OK")


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    if "--selftest" in sys.argv:
        selftest()
        return 0
    lessons, words = read(SEED / "bai_tu_vung.csv"), read(SEED / "tu_vung.csv")
    topics, examples = read(SEED / "chu_diem_ngu_phap.csv"), read(SEED / "vi_du_ngu_phap.csv")
    errors = check(lessons, words) + check_grammar(topics, examples)
    if errors:
        print("\n".join(errors), f"\n{len(errors)} lỗi, chưa ghi gì.")
        return 1
    data = json.loads(APP_JSON.read_text(encoding="utf-8"))
    data["vocab_lessons"] = build(lessons, words)
    data["grammar_levels"] = build_grammar(topics, examples)
    APP_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    for level in LEVELS:
        ls = [x for x in data["vocab_lessons"] if x["level"] == level]
        print(f"{level}: {len(ls)} bài, {sum(len(x['words']) for x in ls)} từ")
    print("Ngữ pháp:", ", ".join(f"{x['level']} {len(x['topics'])}" for x in data["grammar_levels"]), "chủ điểm")
    for rows, name in (lessons, "bài từ vựng"), (topics, "chủ điểm ngữ pháp"):
        print(f"Chưa duyệt: {sum(r.get('Duyệt') != 'Đã duyệt' for r in rows)}/{len(rows)} {name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
