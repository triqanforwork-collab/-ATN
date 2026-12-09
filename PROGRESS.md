# Tiến độ hiện tại

Bản chụp ngắn của Google Sheet "Tiến độ đồ án tốt nghiệp" cho agent không đọc được Sheet. Lệch nhau thì theo Sheet:
https://docs.google.com/spreadsheets/d/1qoR48O5YfPbe9g1Nq3n3hfsmzd9y-R3H5yKsKuLvH9s/edit

**Đồng bộ lần cuối:** 09/12/2026 (Claude Code)

## Sprint hiện tại

- **Sprint 1** (01/12 – 14/12/2026), còn 5 ngày. Mục tiêu: khảo sát bên liên quan, sản phẩm tương tự, khảo sát người học; tìm hiểu công nghệ.
- Cam kết 16 điểm, đã xong 0. Toàn dự án: 5/188 điểm (3%).
- Sprint 0 đã đóng (5/7 điểm): prototype + cụm xác thực chạy trên Pixel 7, commit `96aa86a`.

## Việc đang làm

Cột "Agent" là phân công đề xuất; sinh viên chốt trong cột "Agent phụ trách" của Sheet.

| Mã | Việc | Trạng thái | Agent | Ghi chú |
|---|---|---|---|---|
| PB-01 | Chốt các việc còn mở trong đề cương | Đang làm | Sinh viên | Chờ gửi `Docs/Ha_Anh_Quan_15.docx` để GVHD chốt bản cuối |
| PB-05 | Phân tích các bên liên quan | Đang làm | Claude | Có bảng bước đầu trong `Docs/URD_WeeSay.docx` mục 2.1; thiếu mức ảnh hưởng và cách thu thập yêu cầu |
| PB-06 | So sánh ELSA, Duolingo Max | Đang làm | Claude | Bảng ở `Docs/nghien_cuu_tu_chat.md`; chờ đưa vào báo cáo. Chỉ mô tả, không nhận xét độ chính xác |
| PB-07 | Khảo sát người học bằng Google Form | Cần làm | Sinh viên | Hỏi cô trước; ẩn danh, xin đồng ý, từ 20 câu trả lời |
| PB-08 | Tìm hiểu LLM, prompting, structured output | Cần làm | Claude | Ghi chú kèm nguồn, dùng cho chương tổng quan |
| PB-09 | Thử Whisper qua Groq API với 1 file ghi âm | Cần làm | Codex | Script trong `experiments/`; lấy văn bản + timestamps từng từ; khóa API trong `.env`, không commit |
| PB-10 | Học FastAPI cơ bản | Cần làm | Sinh viên | Việc tự học: agent chỉ giải thích và chấm bài, không làm thay |
| PB-12 | Yêu cầu chức năng và phi chức năng | Đang làm (Sprint 2) | Claude | Đã có URD v1.1 (UR-01..UR-27, NFR, EXT-01..EXT-07); chờ SRS kỹ thuật |

## Vướng mắc / đề xuất

- PB-01 chờ GVHD chốt bản đề cương cuối.
- Repo chưa có `.gitignore` ở gốc. Cần thêm trước khi có `backend/` và `.env` (PB-09 cần khóa Groq).
- Antigravity: URD v1.1 thêm UR-27. Khi mở app, nếu đã lưu phiên đăng nhập thì hiện màn chào mừng (tên người học, linh vật, nút "Vào trang chủ", lựa chọn đăng xuất); chưa đăng nhập thì vào màn đăng nhập. Prototype chưa có màn này.

## Nhật ký agent

Mỗi phiên thêm một dòng ở cuối: ngày | agent | mã PB | đã làm | commit.

- 09/12/2026 | Claude Code | – | Tạo `AGENTS.md`, `PROGRESS.md`, rule cho Antigravity; chuyển nội dung `CLAUDE.md` sang `AGENTS.md` | commit "Thiết lập phối hợp agent"
- 10/12/2026 | Claude Code | PB-12 | URD v1.1: gắn style Heading cho đề mục; "chân dung người dùng" → persona; "hành trình" → "quy trình người dùng"; thêm luồng mở app (màn chào mừng / màn đăng nhập) và UR-27 | 2c14afb
