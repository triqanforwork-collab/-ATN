"""PB-68: kiểm tra nội dung từ vựng của lộ trình ôn tập rồi nạp vào app.

Bản gốc là Google Sheet "Nội dung lộ trình ôn tập WeeSay" (TL-15). Sửa nội dung ở Sheet,
tải 2 tab ra CSV (Tệp > Tải xuống > CSV), ghi đè lên:
    backend/seed/bai_tu_vung.csv   (tab "Bài từ vựng")
    backend/seed/tu_vung.csv       (tab "Từ vựng")
rồi chạy từ thư mục gốc của repo:
    python backend/import_learning.py
Có lỗi thì in ra từng dòng sai và không ghi gì. Kiểm tra chính script: thêm --selftest.

Hiện ghi vào learning_path.json của prototype (chỉ phần từ vựng, ngữ pháp và IPA giữ nguyên).
Khi có backend thì thêm bước ghi vào bảng learning_items, dùng lại check() và build().
"""
import csv
import json
import re
import sys
from pathlib import Path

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


def read(path: Path) -> list[dict]:
    with path.open(encoding="utf-8-sig", newline="") as f:
        return [{k: (v or "").strip() for k, v in row.items() if k} for row in csv.DictReader(f)]


def check(lessons: list[dict], words: list[dict]) -> list[str]:
    """Trả về danh sách lỗi; số dòng là số dòng trên Sheet (dòng 1 là tiêu đề)."""
    errors = []
    by_id = {}
    for n, row in enumerate(lessons, 2):
        at = f"Bài từ vựng, dòng {n}"
        errors += [f"{at}: thiếu {c}" for c in LESSON_COLS if not row.get(c)]
        if row.get("Cấp độ") not in LEVELS:
            errors.append(f"{at}: cấp độ lạ {row.get('Cấp độ')!r}")
        if row.get("Trạng thái") not in ("Đang dùng", "Ngừng dùng"):
            errors.append(f"{at}: trạng thái lạ {row.get('Trạng thái')!r}")
        if row.get("Mã bài") in by_id:
            errors.append(f"{at}: trùng mã bài {row['Mã bài']}")
        by_id[row.get("Mã bài")] = row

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
    print("selftest OK")


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    if "--selftest" in sys.argv:
        selftest()
        return 0
    lessons, words = read(SEED / "bai_tu_vung.csv"), read(SEED / "tu_vung.csv")
    errors = check(lessons, words)
    if errors:
        print("\n".join(errors), f"\n{len(errors)} lỗi, chưa ghi gì.")
        return 1
    data = json.loads(APP_JSON.read_text(encoding="utf-8"))
    data["vocab_lessons"] = build(lessons, words)
    APP_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    for level in LEVELS:
        ls = [x for x in data["vocab_lessons"] if x["level"] == level]
        print(f"{level}: {len(ls)} bài, {sum(len(x['words']) for x in ls)} từ")
    waiting = [r["Mã bài"] for r in lessons if r.get("Duyệt") != "Đã duyệt"]
    print(f"Chưa duyệt: {len(waiting)}/{len(lessons)} bài")
    return 0


if __name__ == "__main__":
    sys.exit(main())
