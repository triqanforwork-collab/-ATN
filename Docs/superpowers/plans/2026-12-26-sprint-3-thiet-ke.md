# Kế hoạch Sprint 3: kiến trúc, CSDL, JSON Schema

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Chốt đủ bản thiết kế để Sprint 4 dựng được backend mà không phải quyết định lại: sơ đồ thành phần, lược đồ CSDL chạy được trên PostgreSQL 16, danh sách API, JSON Schema của kết quả phân tích.

**Architecture:** `backend/db/schema.sql` là nguồn duy nhất của thiết kế CSDL; hình ERD và từ điển dữ liệu sinh từ file này nên không lệch nhau. `backend/app/analysis.py` là nguồn duy nhất của schema phân tích; JSON Schema, script thử prompt và kiểm tra đều dùng lại nó.

**Tech Stack:** PostgreSQL 16, Pydantic 2, Python (vẽ SVG, xuất PNG bằng Edge như `Docs/so_do/ve_uml.py`), python-docx.

**Spec:** `Docs/SRS_WeeSay.docx` v0.6 (mục 2.1, 3, 5, 6.3, 7); quyết định trong `AGENTS.md`.

**Thời gian:** sprint chạy 29/12/2026 – 11/01/2027, làm trước hạn từ 26/12/2026. **Cách chạy:** Claude Code tự làm trong phiên (sinh viên yêu cầu "lên kế hoạch và bắt đầu", 26/12/2026).

| Việc | Điểm | Tiêu chí chấp nhận |
|---|---|---|
| PB-18 | 3 | ERD có khóa chính, khóa ngoại, kiểu dữ liệu |
| PB-17 | 3 | Sơ đồ thành phần và sơ đồ luồng một lượt nói (đã có: `sd_03`) |
| PB-19 | 2 | Đúng với 5 mẫu JSON hợp lệ và 2 mẫu lỗi |

Việc của sinh viên trong sprint: đọc lại và chuyển trạng thái trên Sheet; PB-09 (khóa Groq), PB-10 (bài tập FastAPI) còn từ sprint 1 và cần xong trước khi dựng backend ở Sprint 4.

## Global Constraints

- Hình cùng phong cách 12 hình đã có trong `Docs/so_do/`: Arial, nét `#193B2B`, nền `#EEF5F0`, chữ in ra giấy từ 7,5 pt.
- Tên bảng, cột tiếng Anh viết thường có gạch dưới; mô tả tiếng Việt. Chỉ viết hoa chữ đầu câu và tên riêng.
- Không đổi schema gửi cho LLM: số liệu prompt v1.1 ngày 14/12/2026 đo trên schema này.
- Con số chưa chốt trong SRS vẫn ghi "(chưa chốt)", không tự chốt thay sinh viên.
- Trạng thái "Xong" và Google Sheet: chỉ sinh viên đổi, trừ khi được yêu cầu.

## Quyết định thiết kế mới (ghi vào `AGENTS.md`)

1. **Thêm bảng `study_days` (15 bảng, SRS v0.6 có 14).** `learning_progress` chỉ có một dòng cho mỗi bài và một thời điểm cập nhật, nên học thẻ hôm nay rồi làm luyện tập ngày mai thì mất dấu ngày hôm nay và chuỗi ngày học bị đứt sai.
2. **`sessions.scenario_snapshot` (JSONB):** chép nội dung tình huống lúc bắt đầu phiên, để phiên đang chạy và phiên cũ không đổi theo khi quản trị viên sửa (FR-ADM-06, FR-SUM-05). Phiên cũng ghim hai phiên bản prompt (FR-ADM-30).
3. **`users.token_version`:** đăng xuất, khóa tài khoản, đổi mật khẩu thì tăng 1, mọi JWT cũ hết hiệu lực. Không cần bảng phiên đăng nhập; đổi lại đăng xuất ở một máy là đăng xuất mọi máy.
4. **Mã OTP là cột của `users`:** mỗi tài khoản chỉ có một mã còn hiệu lực, gửi lại thì ghi đè.
5. **Góp ý lấy bằng cách hỏi lại:** `POST /sessions/{id}/turns` trả lời đáp ngay; ứng dụng gọi `GET /turns/{id}/feedback` mỗi giây tới khi có kết quả hoặc quá 30 giây. Không cần giữ kết nối luồng.

## Review Focus

- Ôn một bài qua nhiều ngày: chuỗi ngày học không mất ngày trước.
- Quản trị viên sửa tình huống giữa phiên: phiên đó và phiên cũ giữ nội dung lúc bắt đầu.
- Xóa tài khoản: không còn dòng nào của người đó, số liệu chi phí AI vẫn đủ.
- Mọi mô hình AI lỗi: lượt nói còn để gửi lại, không thể có `errors` khi chưa có `feedback`.
- LLM trả loại lỗi lạ hoặc thiếu trường: bị chặn trước khi lưu.

### Task 1: Schema phân tích (PB-19)

**Files:** Create `backend/app/analysis.py`, `backend/app/analysis_schema.json`, `backend/tests/test_analysis.py`, `backend/tests/analysis_samples.json` (5 mẫu hợp lệ, 2 mẫu lỗi); Modify `experiments/pb21_prompt_v1/schema.py` (nạp lại từ backend)

**Produces:** `AnalysisResult`, `GrammarError`, `ErrorType`, `RelevanceLabel`, `json_schema() -> dict`, `check_against_input(r, turn, target_vocab, milestone_ids) -> list[str]`

- [x] Lấy 5 mẫu hợp lệ, 4 mẫu lấy từ đầu ra thật của Gemini (lần chạy v1.1 few-shot 14/12): câu đúng, một lỗi, ba lỗi (soạn tay), lạc đề, phù hợp một phần; 2 mẫu lỗi: loại lỗi ngoài 8 loại, thiếu `relevance`
- [x] Viết test trước, chạy thấy hỏng vì chưa có `app.analysis`
- [x] Chuyển model từ `experiments/` sang `backend/app/`, giữ nguyên JSON Schema sinh ra (so với bản cũ phải bằng nhau)
- [x] `python backend/tests/test_analysis.py` và `python experiments/pb21_prompt_v1/test_prompts.py` đều đạt; commit `PB-19:`

### Task 2: Lược đồ CSDL (PB-18)

**Files:** Create `backend/db/schema.sql`, `backend/db/test_schema.sql`

**Produces:** 15 bảng; mỗi cột một dòng dạng `ten kieu rang_buoc, -- mô tả` để script ở Task 3 đọc được

- [ ] `test_schema.sql`: nạp 15 tình huống và toàn bộ lộ trình ôn tập thật từ `prototype/app/assets/mock/`, tạo phiên mẫu, `ASSERT` từng mục ở Review Focus, các truy vấn hồ sơ lỗi, chuỗi ngày học, p50/p95; các câu ghi sai phải bị từ chối
- [ ] Chạy trên PostgreSQL 16 trong Docker, sửa tới khi đạt
- [ ] Danh sách giá trị `error_type`, `relevance_label` trong SQL bằng danh sách trong `analysis.py` (thêm vào `test_analysis.py`); commit `PB-18:`

### Task 3: Hình ERD và sơ đồ thành phần (PB-18, PB-17)

**Files:** Create `Docs/so_do/ve_thiet_ke.py` → `erd_tong_quat`, `erd_luyen_noi`, `erd_tai_khoan_on_tap`, `erd_quan_tri`, `tp_he_thong`, `tp_backend` (`.svg`, `.png`)

- [ ] Đọc `schema.sql`; số bảng, cột, khóa ngoại đọc được phải bằng số trong CSDL thật
- [ ] Script tự dừng nếu đường nối cắt qua bảng khác, hai đường chồng nhau hoặc chữ tràn ô
- [ ] Xuất PNG, mở từng hình xem lại; commit `PB-18:`, `PB-17:`

### Task 4: Tài liệu

**Files:** Modify `Docs/SRS_WeeSay.docx` (v0.7), `Docs/Bao_cao_DATN.docx`

- [ ] SRS: hình thành phần (2.1), sửa 5.1, ERD (5.2), từ điển dữ liệu (5.3), bảng API (6.3), phụ lục A; sửa FR-STRK-01, FR-STRK-02 và ghi chú "chưa chốt" ở SD-03 theo quyết định 1 và 5
- [ ] Báo cáo: viết mục 2.4 và 2.9; đánh lại số hình, số bảng phía sau và mọi chỗ nhắc tới chúng
- [ ] Xuất PDF bằng Word, xem lại từng trang đã đổi; commit `PB-17:`, `PB-18:`

### Task 5: Ghi nhận

- [ ] `AGENTS.md` (quyết định, cấu trúc repo), `PROGRESS.md` (đồng bộ Sheet, nhật ký); commit
