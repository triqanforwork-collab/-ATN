"""Nhận xét đã rà tay cho các lần chạy prompt v1 trên gemini-3.1-flash-lite (14/12/2026)."""
REL = ("Chấm theo mốc chưa làm (chưa hỏi lại, chưa nêu số chuyến bay) thay vì theo câu AI hỏi",
       "v1.1: luật chỉ chấm mức độ phù hợp theo câu AI hỏi", "Mới")
LABEL = ("Nhãn file nháp có thể chưa đúng: câu trả lời hợp lý với câu hỏi", "Sinh viên xem lại nhãn khi duyệt", "Cần xem nhãn")
NOTES = {
    ("S101", "Mức độ phù hợp"): REL, ("S107", "Mức độ phù hợp"): REL, ("S108", "Mức độ phù hợp"): REL,
    ("S119", "Mức độ phù hợp"): REL, ("S132", "Mức độ phù hợp"): REL, ("S202", "Mức độ phù hợp"): REL,
    ("S008", "Mức độ phù hợp"): LABEL, ("S015", "Mức độ phù hợp"): LABEL,
    ("S237", "Ngữ pháp – phát hiện"): ("\"I stay\" chấp nhận được trong văn nói; nhãn tense có thể quá chặt",
                                         "Sinh viên xem lại nhãn khi duyệt", "Cần xem nhãn"),
    ("S183", "Ngữ pháp – loại lỗi"): ("few-shot: other và word_order đều hợp lý; zero-shot: sửa 'discuss' thành chính nó",
                                      "Thống nhất loại lỗi trong hướng dẫn gán nhãn; v1.1: cấm sửa mà không đổi gì", "Mới"),
    ("S176", "Ngữ pháp – phát hiện"): ("Lỗi nội dung (nói điểm yếu khi được hỏi điểm mạnh) bị báo thành lỗi ngữ pháp",
                                       "v1.1: lỗi nội dung thuộc mức độ phù hợp, không phải ngữ pháp", "Mới"),
}

# Lần chạy trên gemini-3.5-flash-lite (v1 và v1.1), 14/12/2026.
TYPE_SUGGEST = ("Mô hình xếp 'suggest him to choose' vào word_form; đây là lỗi cấu trúc động từ (other)",
                "Thêm ví dụ cấu trúc động từ (suggest/want/let + V) cho loại other trong prompt hoặc hướng dẫn gán nhãn", "Mới")
NOTES_35 = {
    ("S008", "Mức độ phù hợp"): LABEL, ("S015", "Mức độ phù hợp"): LABEL,
    ("S237", "Ngữ pháp – phát hiện"): NOTES[("S237", "Ngữ pháp – phát hiện")],
    ("S079", "Ngữ pháp – phát hiện"): ("\"I stay here until Sunday\" dùng hiện tại đơn cho kế hoạch, chấp nhận được trong văn nói",
                                       "Sinh viên xem lại nhãn khi duyệt", "Cần xem nhãn"),
    ("S183", "Ngữ pháp – loại lỗi"): ("other / word_order / preposition đều có lý: cần một quy ước", "Thống nhất loại lỗi trong hướng dẫn gán nhãn", "Cần xem nhãn"),
    ("S183", "Bịa so với đầu vào"): ("zero-shot vẫn sửa mà không đổi gì dù v1.1 đã cấm", "Backend coi đây là đầu ra sai: thử lại; giữ few-shot", "Mới"),
    ("S280", "Ngữ pháp – loại lỗi"): TYPE_SUGGEST,
    ("S101", "Mức độ phù hợp"): ("zero-shot vẫn chấm theo mốc chưa làm; few-shot v1.1 đã hết", "Dùng few-shot cho sản phẩm", "Chấp nhận"),
    ("S144", "Mức độ phù hợp"): ("Đọc nhầm câu AI hỏi (next weekend thành cuối tuần vừa rồi), chấm off_topic", "Theo dõi ở các lần chạy sau; few-shot không gặp", "Mới"),
    ("S176", "Mức độ phù hợp"): ("partially_relevant hay off_topic đều có lý (đúng chủ đề phỏng vấn, sai câu hỏi)", "Thêm ví dụ ranh giới vào hướng dẫn gán nhãn", "Cần xem nhãn"),
    ("S198", "Mức độ phù hợp"): ("Hạ mức phù hợp vì lỗi 'interesting', trái luật ngữ pháp không ảnh hưởng mức độ phù hợp", "Theo dõi; few-shot không gặp", "Mới"),
}
