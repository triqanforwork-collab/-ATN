"""PB-36: cài lỗi ngữ pháp theo luật vào các câu đúng để bù loại lỗi còn thiếu.

Đọc tab "Du lieu" của file nháp, lấy các câu "Có lỗi ngữ pháp?" = "không",
mỗi câu thử 7 luật (mỗi luật ứng với một loại lỗi), luật nào áp được thì sinh
một câu sai. Kết quả là CSV cùng cột với tab "Du lieu", Nguồn = "luật",
để dán thẳng vào file nhãn rồi DUYỆT TAY (luật dùng regex nên có câu sinh ra
vẫn đúng hoặc không tự nhiên; câu đó thì bỏ).

Câu sinh ra giữ nguyên cột "Tập" của câu gốc: câu gốc ở dev thì câu sai cũng ở
dev, tránh hai câu gần giống nhau nằm ở hai tập khác nhau (rò rỉ dev sang test).

Loại "other" không có luật: lỗi cấu trúc quá đa dạng, để gán tay.

Chạy:
    python inject_errors.py ../../Docs/Response_evaluation_samples_300.xlsx out.csv
    python inject_errors.py in.xlsx out.csv --types word_order,preposition --max-per-type 30
    python inject_errors.py --selftest
"""
import argparse
import csv
import random
import re
import sys

# --- Từ điển nhỏ cho các luật ------------------------------------------------

# Quá khứ bất quy tắc -> nguyên mẫu (lỗi thì: dùng hiện tại khi phải dùng quá khứ).
IRREGULAR_PAST = {
    "went": "go", "was": "is", "were": "are", "had": "have", "did": "do",
    "made": "make", "took": "take", "saw": "see", "came": "come", "got": "get",
    "ate": "eat", "bought": "buy", "met": "meet", "left": "leave", "felt": "feel",
    "spent": "spend", "told": "tell", "said": "say", "found": "find",
    "thought": "think", "brought": "bring", "taught": "teach", "wrote": "write",
    "drove": "drive", "flew": "fly", "slept": "sleep", "lost": "lose",
    "began": "begin", "chose": "choose", "gave": "give", "knew": "know",
    "ran": "run", "sat": "sit", "spoke": "speak", "stood": "stand",
    "swam": "swim", "won": "win", "became": "become", "kept": "keep",
    "led": "lead", "paid": "pay", "sent": "send", "built": "build",
    "learnt": "learn", "forgot": "forget", "understood": "understand",
}
# Động từ có quy tắc mà nguyên mẫu tận cùng bằng "e" (liked -> like, không phải lik).
E_BASES = {
    "like", "love", "live", "arrive", "decide", "use", "close", "change", "hope",
    "move", "prepare", "practice", "receive", "serve", "smile", "taste", "invite",
    "believe", "complete", "create", "dance", "describe", "improve", "manage",
    "place", "share", "solve", "organize", "apologize", "realize", "promise",
    "continue", "graduate", "celebrate", "explore", "relax", "reserve", "book",
}
# Tính từ đuôi -ed, không phải quá khứ của động từ: không đụng vào.
ED_ADJECTIVES = {
    "interested", "excited", "tired", "bored", "worried", "married", "crowded",
    "surprised", "satisfied", "disappointed", "experienced", "qualified",
    "detailed", "related", "need", "red", "bed", "shed", "used", "based",
    "confused", "scared", "pleased", "relaxed", "amazed", "annoyed", "delayed",
}
PREP_SWAP = {
    "in": "at", "at": "in", "on": "in", "for": "to", "to": "for",
    "with": "by", "from": "of", "about": "of", "during": "in",
}
WORD_FORM = {
    "interested": "interesting", "interesting": "interested",
    "excited": "exciting", "exciting": "excited", "bored": "boring",
    "boring": "bored", "tired": "tiring", "comfortable": "comfort",
    "beautiful": "beauty", "different": "difference", "important": "importance",
    "responsible": "responsibility", "successful": "success",
    "quickly": "quick", "easily": "easy", "carefully": "careful",
    "experienced": "experience", "delicious": "deliciously",
    "friendly": "friend", "helpful": "help", "confident": "confidence",
    "happy": "happiness", "healthy": "health", "safely": "safe",
}
QUANTIFIERS = r"two|three|four|five|six|seven|eight|nine|ten|many|several|few|\d+"

# --- Hàm phụ -----------------------------------------------------------------


def _keep_case(src, new):
    """Giữ chữ hoa đầu từ như bản gốc (đầu câu)."""
    return new[:1].upper() + new[1:] if src[:1].isupper() else new


def _swap(sentence, m, new, group=0):
    """Thay nhóm `group` của match m bằng `new`, trả về (câu sai, đoạn sai, đoạn đúng)."""
    a, b = m.span(group)
    old = sentence[a:b]
    new = _keep_case(old, new)
    return sentence[:a] + new + sentence[b:], new, old


def _strip_plural(word):
    w = word.lower()
    if w.endswith("ies") and len(w) > 4:
        return word[:-3] + "y"
    if re.search(r"(ch|sh|x|ss)es$", w):
        return word[:-2]
    if w.endswith("s") and not w.endswith(("ss", "us", "is")):
        return word[:-1]
    return None


def _past_to_base(word):
    w = word.lower()
    if w in IRREGULAR_PAST:
        return IRREGULAR_PAST[w]
    if not w.endswith("ed") or w in ED_ADJECTIVES or len(w) < 5:
        return None
    if w.endswith("ied"):
        return w[:-3] + "y"
    if w[:-1] in E_BASES:
        return w[:-1]
    if re.search(r"([bdgmnpt])\1ed$", w):  # stopped -> stop
        return w[:-3]
    return w[:-2]


# --- 7 luật, mỗi luật trả về danh sách ứng viên (câu sai, đoạn sai, đoạn đúng) --


def rule_article(s):
    out = []
    for m in re.finditer(r"\b(a|an|the) (\w+)", s, re.I):
        art, nxt = m.group(1), m.group(2)
        # Bỏ mạo từ: "have a reservation" -> "have reservation".
        out.append((s[: m.start()] + _keep_case(art, nxt) + s[m.end():], _keep_case(art, nxt), m.group(0)))
        # Đổi a <-> an sai âm đầu: "a apple" / "an table".
        if art.lower() in ("a", "an"):
            wrong = "an" if art.lower() == "a" else "a"
            vowel = nxt[0].lower() in "aeiou"
            if (wrong == "an") != vowel:
                new = _keep_case(art, wrong) + " " + nxt
                out.append((s[: m.start()] + new + s[m.end():], new, m.group(0)))
    return out


def rule_sva(s):
    out = []
    pairs = {"is": "are", "was": "were", "has": "have", "does": "do"}
    for m in re.finditer(r"\b(he|she|it|this|that|there) (is|was|has|does)\b", s, re.I):
        out.append(_swap(s, m, pairs[m.group(2).lower()], 2))
    rev = {"are": "is", "were": "was", "have": "has", "do": "does", "am": "is"}
    for m in re.finditer(r"\b(i|we|they|you) (are|were|have|do|am)\b", s, re.I):
        out.append(_swap(s, m, rev[m.group(2).lower()], 2))
    # he/she/it + động từ thêm s -> bỏ s: "she works" -> "she work".
    for m in re.finditer(r"\b(he|she|it) (\w+s)\b", s, re.I):
        verb = m.group(2).lower()
        if verb in pairs or verb in ("always", "sometimes", "is", "was", "has", "does"):
            continue
        base = _strip_plural(m.group(2))
        if base:
            out.append(_swap(s, m, base, 2))
    return out


def rule_tense(s):
    out = []
    for m in re.finditer(r"\b\w+\b", s):
        base = _past_to_base(m.group(0))
        if base:
            out.append(_swap(s, m, base))
    return out


def rule_preposition(s):
    return [_swap(s, m, PREP_SWAP[m.group(0).lower()])
            for m in re.finditer(r"\b(" + "|".join(PREP_SWAP) + r")\b", s, re.I)]


def rule_word_order(s):
    out = []
    # "Can I have ...?" -> "I can have ...?"
    m = re.match(r"^(can|could|would|will|should|may) (i|you|we|he|she|they)\b", s, re.I)
    if m:
        new = _keep_case(m.group(1), m.group(2)) + " " + m.group(1).lower()
        new = new if m.group(2).lower() != "i" else "I " + m.group(1).lower()
        out.append((new + s[m.end():], new, m.group(0)))
    # Câu hỏi gián tiếp: "where the station is" -> "where is the station".
    for m in re.finditer(r"\b(where|what|when|how|why) (the \w+|it|he|she|they|this) (is|are|was)\b", s, re.I):
        new = f"{m.group(1)} {m.group(3)} {m.group(2)}"
        out.append((s[: m.start()] + new + s[m.end():], new, m.group(0)))
    # Trạng từ tần suất đứng sau động từ: "I usually go" -> "I go usually".
    for m in re.finditer(r"\b(always|usually|often|sometimes|never) (\w+)\b", s, re.I):
        if m.group(2).lower() in ("a", "an", "the", "to"):
            continue
        new = f"{m.group(2)} {m.group(1)}"
        out.append((s[: m.start()] + new + s[m.end():], new, m.group(0)))
    return out


def rule_word_form(s):
    return [_swap(s, m, WORD_FORM[m.group(0).lower()])
            for m in re.finditer(r"\b(" + "|".join(WORD_FORM) + r")\b", s, re.I)]


def rule_plural(s):
    out = []
    for m in re.finditer(r"\b(" + QUANTIFIERS + r") (\w+)\b", s, re.I):
        single = _strip_plural(m.group(2))
        if single:
            out.append(_swap(s, m, single, 2))
    return out


RULES = {
    "tense": rule_tense, "article": rule_article, "sva": rule_sva,
    "preposition": rule_preposition, "word_order": rule_word_order,
    "word_form": rule_word_form, "plural": rule_plural,
}

# --- Đọc/ghi file ------------------------------------------------------------


def load_correct_rows(xlsx_path):
    import openpyxl  # chỉ cần khi chạy thật, không cần cho --selftest

    ws = openpyxl.load_workbook(xlsx_path, read_only=True, data_only=True)["Du lieu"]
    rows = list(ws.iter_rows(values_only=True))
    header, data = list(rows[0]), [list(r) for r in rows[1:] if r[0]]
    col = header.index
    return header, [r for r in data if r[col("Có lỗi ngữ pháp?")] == "không"]


def inject(header, rows, types, max_per_type, seed):
    rng = random.Random(seed)
    col = header.index
    by_type = {t: [] for t in types}
    for r in rows:
        sentence = r[col("Câu trả lời của người học")]
        for t in types:
            cands = [c for c in RULES[t](sentence) if c[0] != sentence]
            if cands:
                by_type[t].append((r, t, rng.choice(cands)))
    out = []
    for t in types:
        picked = by_type[t]
        if max_per_type and len(picked) > max_per_type:
            picked = rng.sample(picked, max_per_type)
        out.extend(picked)
    result = []
    for i, (r, t, (wrong, span_wrong, span_right)) in enumerate(out, 1):
        new = list(r)
        new[col("ID")] = f"R{i:03d}"
        new[col("Câu trả lời của người học")] = wrong
        new[col("Có lỗi ngữ pháp?")] = "có"
        new[col("Số lỗi")] = 1
        new[col("Lỗi 1 – đoạn sai")] = span_wrong
        new[col("Lỗi 1 – sửa thành")] = span_right
        new[col("Lỗi 1 – loại")] = t
        # Hiện tại thay cho quá khứ thường chỉ sai khi biết câu hỏi -> cần ngữ cảnh.
        new[col("Lỗi 1 – cần ngữ cảnh?")] = "có" if t == "tense" else "không"
        new[col("Câu đã sửa")] = r[col("Câu trả lời của người học")]
        new[col("Nguồn")] = "luật"
        new[col("Trạng thái duyệt")] = "Chưa duyệt"
        new[col("Người duyệt")] = None
        new[col("Ghi chú")] = f"cài lỗi từ {r[col('ID')]}"
        result.append(new)
    return result


def selftest():
    cases = {
        "article": ("Yes, I have a reservation for two people.", "Yes, I have reservation for two people."),
        "sva": ("She works at a bank.", "She work at a bank."),
        "tense": ("Last weekend I visited my grandparents.", "Last weekend I visit my grandparents."),
        "preposition": ("I arrived at the airport.", "I arrived in the airport."),
        "word_order": ("Can I have the bill, please?", "I can have the bill, please?"),
        "word_form": ("I am interested in this job.", "I am interesting in this job."),
        "plural": ("I want to stay for three nights.", "I want to stay for three night."),
    }
    for t, (src, expected) in cases.items():
        got = [c[0] for c in RULES[t](src)]
        assert expected in got, f"{t}: {expected!r} không có trong {got}"
    assert _past_to_base("liked") == "like" and _past_to_base("stopped") == "stop"
    assert _past_to_base("studied") == "study" and _past_to_base("interested") is None
    assert rule_word_order("Could you tell me where the station is?")[1][0] == \
        "Could you tell me where is the station?"
    assert rule_tense("I am tired.") == []  # tính từ -ed không bị đụng
    print("selftest OK")


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("xlsx", nargs="?")
    p.add_argument("out_csv", nargs="?")
    p.add_argument("--types", default=",".join(RULES), help="các loại lỗi, cách nhau dấu phẩy")
    p.add_argument("--max-per-type", type=int, default=0, help="tối đa bao nhiêu câu mỗi loại (0 = không giới hạn)")
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--selftest", action="store_true")
    a = p.parse_args()
    if a.selftest:
        return selftest()
    if not (a.xlsx and a.out_csv):
        p.error("cần xlsx và out_csv")
    types = [t.strip() for t in a.types.split(",")]
    bad = [t for t in types if t not in RULES]
    if bad:
        p.error(f"loại không có luật: {bad}; có: {list(RULES)}")
    header, rows = load_correct_rows(a.xlsx)
    result = inject(header, rows, types, a.max_per_type, a.seed)
    # utf-8-sig để Excel mở đúng tiếng Việt.
    with open(a.out_csv, "w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(result)
    counts = {t: sum(1 for r in result if r[header.index("Lỗi 1 – loại")] == t) for t in types}
    print(f"{len(rows)} câu đúng -> {len(result)} câu sai: {counts}", file=sys.stderr)


if __name__ == "__main__":
    main()
