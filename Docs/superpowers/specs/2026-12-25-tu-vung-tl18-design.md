# Bổ sung từ vựng A2–B2 từ TL-18

Ngày: 25/12/2026 · Mã việc: PB-68 · Trạng thái: sinh viên chọn cách 1 (chọn lọc A2–B2) ngày 25/12/2026.

## Mục đích

App có 12 bài, 182 từ; A2, B1, B2 mỗi cấp chỉ 2 bài. TL-18 "Bộ từ vựng A1-C2 đề xuất" có khoảng 1.060 từ. Lấy từ đó phần hợp với UR-29 (từ vựng A1–B2) để lấp chỗ thiếu.

## Phạm vi

- **Làm:** 16 bài mới, 253 từ (A2 1 bài, B1 5 bài, B2 10 bài); Sheet TL-15 theo cấu trúc bài → từ; script kiểm tra và sinh `learning_path.json`.
- **Không làm:** C1–C2 (ngoài UR-29), bảng CSDL `learning_items` (chờ backend), ngữ pháp và IPA, cột "Cụm từ", "Paraphrase" của TL-18 (thẻ không có chỗ hiện).
- **Tránh:** chép cột "Câu gốc" của TL-18 (có vẻ trích từ đề IELTS); đổi mã 12 bài đã có.

## Các cách đã cân nhắc

| Cách | Lý do |
|---|---|
| **Chọn lọc A2–B2** (sinh viên chọn) | Đúng UR-29, duyệt hết được |
| Nạp cả TL-18 | Khoảng 60 bài, hơn 1.000 câu dịch phải duyệt, phải mở rộng URD và SRS sang C1–C2 |
| Chờ backend | App thiếu nội dung đến sprint 6–8 |

## Luật chọn và soạn

- Lấy mọi từ A2, B1, B2 của tab `TOEIC_600` chưa có trong app; thêm 64 từ B2 của tab `Tu_vung` ở 4 chủ đề gần với hội thoại (giáo dục, kinh doanh, sức khỏe, công nghệ).
- Một từ có hai nhãn trình độ ở hai tab thì theo `TOEIC_600`.
- Mỗi từ một nghĩa ngắn, khớp câu ví dụ, không trùng nghĩa với từ khác trong bài (nghĩa là đáp án trắc nghiệm).
- Câu ví dụ viết mới, ngắn, nói được trong hội thoại, chứa nguyên dạng từ để app tô đậm; kèm bản dịch.
- Cụm có `be` thì bỏ `be` ("in charge of"). Phiên âm theo kiểu của app: không dấu chấm tách âm tiết, `(r)` ở cuối.
- Bài mới xếp sau các bài đã có của cùng trình độ.

## Bài mới

| Cấp | Mã bài (số từ) |
|---|---|
| A2 | `v_a2_shop` (18) |
| B1 | `v_b1_shopping` (16), `v_b1_job` (16), `v_b1_meeting` (16), `v_b1_computer` (16), `v_b1_trade` (15) |
| B2, TOEIC | `v_b2_contract` (15), `v_b2_recruit` (16), `v_b2_productive` (15), `v_b2_office` (16), `v_b2_shipping` (15), `v_b2_market` (15) |
| B2, `Tu_vung` | `v_b2_study` (16), `v_b2_business` (16), `v_b2_health` (16), `v_b2_tech` (16) |

## Luồng dữ liệu

TL-15 (Google Sheet, bản gốc) → tải 2 tab ra `backend/seed/bai_tu_vung.csv` và `tu_vung.csv` → `backend/import_learning.py` kiểm tra → `learning_path.json`. Khi có backend thì script này thêm bước ghi vào `learning_items`.

- Tab `Bài từ vựng`: Mã bài, Cấp độ, Tên bài, Biểu tượng, Trạng thái, Nguồn, Duyệt.
- Tab `Từ vựng`: Mã bài, Từ, Phiên âm, Từ loại, Nghĩa, Câu ví dụ, Nghĩa câu ví dụ, Cách viết chấp nhận khi nói (cách nhau bằng `;`).
- Ba tab cũ đổi tên thêm "(cũ)" và ẩn đi, không xóa.

## Kế hoạch

1. Ghi 28 bài, 435 từ vào TL-15.
2. `backend/import_learning.py`: `check(lessons, words) -> list[str]` trả danh sách lỗi kèm số dòng; `build(lessons, words) -> list[dict]` sinh `vocab_lessons`. Có lỗi thì không ghi gì. `--selftest` thử từng loại lỗi: thiếu trường, trùng mã bài, mã bài không tồn tại, từ loại lạ, trùng từ trong một cấp, câu ví dụ không chứa từ, bài ngoài 15–20 từ, bài "Ngừng dùng" bị bỏ qua.
3. `Labels.lessonIcons` thêm biểu tượng cho bài mới; test nội dung kiểm tra số bài, số từ từng cấp và 15–20 từ mỗi bài.
4. `flutter analyze`, `flutter test`, xem lộ trình B1, B2 trên web.
5. Sinh viên duyệt nội dung trên Sheet (cột Duyệt); sửa ở Sheet thì tải lại CSV và chạy lại script.
