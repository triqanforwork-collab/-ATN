"""Sinh create_form.gs (Apps Script tạo Google Form) từ Docs/Khao_sat_nguoi_hoc_PB07.xlsx.

Chạy: python xlsx2gs.py
Câu có "Quyết định" = Bỏ thì không đưa vào form. Câu "Sửa" phải sửa thẳng nội dung trong file Excel trước.
"""
import json
import re
from pathlib import Path

import openpyxl

HERE = Path(__file__).parent
SRC = HERE.parents[1] / "Docs" / "Khao_sat_nguoi_hoc_PB07.xlsx"

TEMPLATE = """// Sinh tự động bằng xlsx2gs.py từ Docs/Khao_sat_nguoi_hoc_PB07.xlsx. Không sửa tay.
// Cách dùng: đăng nhập tài khoản đồ án, mở https://script.new, dán toàn bộ file này, bấm Chạy.
const DATA = %s;

function createSurveyForm() {
  // false = chưa xuất bản: chờ GVHD duyệt xong mới bấm Xuất bản trong form.
  const form = FormApp.create(DATA.title, false);
  form.setTitle(DATA.title)
    .setDescription(DATA.intro)
    .setConfirmationMessage(DATA.outro)
    .setCollectEmail(false)            // ẩn danh
    .setLimitOneResponsePerUser(false) // giới hạn 1 lần sẽ bắt đăng nhập Google
    .setAllowResponseEdits(false)
    .setPublishingSummary(false)
    .setProgressBar(true);

  DATA.sections.forEach(function (s, i) {
    // Phần 0 nằm ở trang đầu, ngay dưới lời mời; các phần sau mỗi phần một trang.
    if (i > 0) form.addPageBreakItem().setTitle(s.title);
    s.questions.forEach(function (q) { addQuestion(form, q); });
  });

  Logger.log('Link sửa: ' + form.getEditUrl());
  Logger.log('Link trả lời: ' + form.getPublishedUrl());
}

function addQuestion(form, q) {
  let item;
  if (q.type === 'radio') {
    item = form.addMultipleChoiceItem();
    if (q.consent) {
      // Không đồng ý thì gửi form luôn, không hỏi thêm câu nào.
      const go = FormApp.PageNavigationType;
      item.setChoices(q.options.map(function (o) {
        return item.createChoice(o, /không đồng ý/.test(o) ? go.SUBMIT : go.CONTINUE);
      }));
    } else {
      item.setChoiceValues(q.options);
    }
    if (q.other) item.showOtherOption(true);
  } else if (q.type === 'checkbox') {
    item = form.addCheckboxItem().setChoiceValues(q.options);
    if (q.other) item.showOtherOption(true);
    if (q.max) {
      item.setValidation(FormApp.createCheckboxValidation()
        .setHelpText('Bạn chọn tối đa ' + q.max + ' ý nhé.')
        .requireSelectAtMost(q.max).build());
    }
  } else if (q.type === 'scale') {
    item = form.addScaleItem().setBounds(1, 5).setLabels(q.options[0], q.options[1]);
  } else {
    item = form.addParagraphTextItem();
  }
  item.setTitle(q.title).setRequired(q.required);
}
"""

TYPES = {"Trắc nghiệm": "radio", "Hộp kiểm": "checkbox", "Thang đo tuyến tính": "scale", "Đoạn": "text"}


def read_survey(path=SRC):
    ws = openpyxl.load_workbook(path)["Câu hỏi"]
    data = {"title": "Khảo sát nhu cầu luyện hội thoại tiếng Anh với AI", "intro": "", "outro": "", "sections": []}
    for row in ws.iter_rows(min_row=2, values_only=True):
        no, _, text, kind, options, required = row[:6]
        decision = str(row[9] or "").strip()
        if isinstance(no, str) and re.match(r"Phần \d", no):
            data["sections"].append({"title": re.sub(r"^Phần \d+\.\s*", "", no), "questions": []})
        elif no is None and text and text.startswith("[Mô tả"):
            key = "outro" if "cuối" in text[: text.index("]")] else "intro"
            data[key] = text[text.index("]") + 1 :].strip()
        elif isinstance(no, (int, float)) and decision != "Bỏ":
            q = {"no": int(no), "title": text, "type": TYPES[kind], "required": required == "Có"}
            if q["type"] == "scale":
                q["options"] = [p.split("=")[1].strip() for p in options.split("…")]
            elif q["type"] != "text":
                opts = [o.strip() for o in options.split("\n") if o.strip()]
                q["other"] = "Khác" in opts  # dùng ô "Mục khác" có sẵn của Google Form
                q["options"] = [o for o in opts if o != "Khác"]
            if m := re.search(r"chọn tối đa (\d+)", text):
                q["max"] = int(m[1])
            if no == 1:
                q["consent"] = True
            data["sections"][-1]["questions"].append(q)
    data["sections"] = [s for s in data["sections"] if s["questions"]]
    return data


if __name__ == "__main__":
    data = read_survey()
    qs = [q for s in data["sections"] for q in s["questions"]]
    assert data["intro"] and data["outro"] and qs[0].get("consent")
    (HERE / "create_form.gs").write_text(TEMPLATE % json.dumps(data, ensure_ascii=False, indent=2), encoding="utf8")
    print(f"{len(qs)} câu, {len(data['sections'])} phần → create_form.gs")
