# Đồ án tốt nghiệp – Đề tài số 15 (KMA)

File này dùng chung cho mọi agent làm việc trên repo (Claude Code, Antigravity). Đọc hết trước khi làm. Tình hình hiện tại xem `PROGRESS.md`.

**Tên đề tài:** Xây dựng ứng dụng luyện hội thoại tiếng Anh sử dụng AI với cơ chế đánh giá và phản hồi cá nhân hóa.
Sinh viên Hà Anh Quân (CT7C). GVHD: ThS. Thái Thị Thanh Vân. Thời gian: 01/12/2026 – 09/05/2027.
**Tên app:** WeeSay (chốt 27/11/2026). Logo định hướng: linh vật mèo hoạt hình dễ thương, xanh lá – trắng.

Người học chọn tình huống, nói bằng giọng với AI nhập vai. Mỗi lượt được chấm ngầm theo 4 tiêu chí, góp ý bằng tiếng Việt, lưu hồ sơ lỗi để gợi ý tình huống tiếp theo. Độ tin cậy của phần chấm được đo định lượng trên bộ dữ liệu có nhãn, so với baseline.

**Nguồn sự thật:** `Docs/Ha_Anh_Quan_15.docx` (đề cương mới nhất) và `Docs/nghien_cuu_tu_chat.md` (tổng hợp quyết định từ Claude chat, 13/11/2026). Tài liệu cũ hơn mâu thuẫn thì theo hai file này.

## Phân công agent

Mỗi việc trong Product Backlog có mã `PB-xx` và cột "Agent phụ trách". Chỉ làm việc được giao cho mình; thấy việc khác cần làm thì ghi vào `PROGRESS.md` mục "Vướng mắc / đề xuất", không tự làm.

| Agent | Vai trò | Được sửa |
|---|---|---|
| **Claude Code** | Trưởng nhóm kỹ thuật: kiến trúc, logic, backend, viết báo cáo, giữ `AGENTS.md` và `PROGRESS.md` cập nhật; từ 11/12/2026 kiêm thực thi và kiểm tra (test, sửa bug, tự review, script thử nghiệm) | `prototype/app/lib/models/`, `prototype/app/lib/data/`, `prototype/app/lib/admin/`, `prototype/app/lib/main_admin.dart`, `prototype/app/test/`, `experiments/`, `backend/` (khi có), `Docs/`, `AGENTS.md`, `CLAUDE.md`, `PROGRESS.md` |
| **Antigravity** | Giao diện Flutter: dựng màn hình từ spec/mockup, chạy app để xem trực tiếp | `prototype/app/lib/screens/`, `prototype/app/lib/features/`, `prototype/app/lib/core/theme/`, `prototype/app/assets/` |
| **Sinh viên** | PO/BA: chốt yêu cầu, làm việc với GVHD, khảo sát người dùng, tự học (Python/FastAPI, Flutter) | Mọi thứ |

Ngoài vùng của mình: chỉ đọc. Cần sửa file của agent khác thì ghi đề xuất vào `PROGRESS.md`.

**Từ 11/12/2026:** Codex rời nhóm (hết gói). Việc test, review, sửa bug và script thử nghiệm do Claude Code làm; code tự viết thì chạy `flutter analyze`, `flutter test` và tự rà lại trước khi commit.

**Tạm thời từ 10/12/2026:** Antigravity dừng (hết gói). Claude Code nhận thêm việc giao diện và được sửa vùng của Antigravity cho đến khi sinh viên báo Antigravity làm lại.

## Quy tắc phối hợp

- **Nguồn tiến độ chính là Google Sheet** "Tiến độ đồ án tốt nghiệp" (tab Tổng quan, Product Backlog, Sprint, Nhật ký): https://docs.google.com/spreadsheets/d/1qoR48O5YfPbe9g1Nq3n3hfsmzd9y-R3H5yKsKuLvH9s/edit
- Mỗi lần chạy thử prompt/mô hình ghi vào tab "Thử nghiệm prompt" của Sheet tiến độ (1 dòng tổng kết + 1 dòng mỗi chỗ sai: câu nào, tiêu chí nào, nhãn đúng, mô hình trả, nguyên nhân, hướng xử lý, trạng thái). Sinh dòng bằng `experiments/pb21_prompt_v1/log_findings.py`.
- Tab "Tài liệu" của Sheet tiến độ là danh mục tài liệu dự án (mã `TL-xx`, loại, trạng thái Chưa làm / Đang làm / Chờ duyệt / Xong / Tham khảo, phiên bản, mã PB, bản gốc, link xem). Bản gốc luôn ở repo; Drive chỉ là bản để xem, chỉ upload khi sinh viên yêu cầu, rồi dán link vào cột "Link xem". Thư mục Drive: https://drive.google.com/drive/folders/1Nizek9zl4x7vh2AgigKKCzOwmke0nXlM (file `.docx`/`.xlsx` giữ nguyên định dạng, file `.md` chuyển thành Google Docs để đọc).
- **Tài khoản Google của đồ án là triqan.forwork@gmail.com** (sinh viên chốt 14/12/2026). Connector Drive/Sheets của Claude đăng nhập bằng tài khoản letiep261004, nên mọi file hoặc thư mục tạo qua connector phải cấp quyền sửa (`writer`) cho triqan.forwork@gmail.com ngay sau khi tạo; file tạo trong thư mục Drive đồ án tự kế thừa quyền của thư mục.
- `PROGRESS.md` là bản chụp ngắn của Sheet cho agent không đọc được Sheet. Không chép cả backlog vào đó. Sheet và `PROGRESS.md` lệch nhau thì theo Sheet.
- Bắt đầu phiên: đọc `PROGRESS.md` và `git log --oneline -15` để biết agent khác vừa làm gì.
- Commit nhỏ, mỗi commit một việc, thông điệp bắt đầu bằng mã việc: `PB-09: thử Whisper qua Groq với 1 file ghi âm`.
- Kết thúc phiên: thêm một dòng vào mục "Nhật ký agent" của `PROGRESS.md` (ngày, agent, mã PB, đã làm gì, commit), rồi commit.
- Không chạy hai agent cùng sửa một file một lúc. Không `git push --force`, không sửa lịch sử commit.
- Chỉ sinh viên đổi trạng thái việc trong Sheet sang "Xong" (theo Definition of Done).

## Definition of Done

Một việc chỉ chuyển sang Xong khi:
1. Đạt đủ tiêu chí chấp nhận của việc đó.
2. Code: chạy được trên máy thật hoặc máy ảo và đã commit lên git.
3. Tài liệu: đã đưa vào file báo cáo, đúng định dạng mẫu, đã đọc lại.
4. Có link kết quả ở cột "Kết quả / link" trong Product Backlog.

## Phạm vi sản phẩm (cô chốt 06/11/2026)

- 1 app di động (Android, iOS) cho người học + 1 web quản trị, **cùng mã nguồn Flutter** (web quản trị = Flutter web, phân quyền admin).
- Web quản trị:
  - Bắt buộc: quản lý tình huống, người dùng, thống kê tổng quan.
  - Nên có: xem lại phiên luyện, theo dõi AI (độ trễ, lỗi, chi phí từ `llm_calls`), xuất CSV, cấu hình mô hình mặc định và dự phòng.
  - Mở rộng: quản lý prompt, đánh dấu góp ý sai.
- Ngoài phạm vi: chấm phát âm mức âm vị, hội thoại thời gian thực, fine-tune LLM (chỉ làm bộ phân loại nhỏ cho tiêu chí mức độ phù hợp nếu cô yêu cầu).

## Công nghệ

| Thành phần | Công nghệ |
|---|---|
| App + web quản trị | Flutter (Dart); TTS `flutter_tts` |
| Backend | Python + FastAPI, Pydantic, psycopg 3 (viết SQL thẳng, không dùng ORM, để `schema.sql` là nguồn duy nhất của các bảng), JWT, bcrypt/argon2 |
| CSDL | PostgreSQL 16 |
| STT | Whisper large-v3-turbo qua Groq API (word timestamps) |
| LLM chính | Gemini 3.5 Flash-Lite (Gemini API, mã `gemini-3.5-flash-lite`; sinh viên chốt 14/12/2026 dùng bản Flash-Lite mới nhất, đề cương ghi 3.1) |
| So sánh / dự phòng | GPT-6 Luna (OpenAI), Claude Haiku 5.5 (Anthropic): cùng phân khúc giá rẻ |
| Baseline | LanguageTool (local), Sentence Transformers, spaCy |
| Đo đạc | scikit-learn, jiwer |
| Triển khai | Docker Compose: `backend`, `db` (postgres:16), `languagetool` (erikvl87/languagetool), `admin-web` (nginx). Máy chủ: Azure for Students / Hetzner CX22 / VPS VN |

Mục đích so sánh 3 mô hình: **chọn mô hình cho sản phẩm dựa trên số liệu + làm mô hình dự phòng**, không phải nghiên cứu so sánh thuần.

## Kiến trúc

**CSDL** (chốt 26/12/2026, 15 bảng; nguồn duy nhất là `backend/db/schema.sql`): `users` (có cột `settings` JSONB cho cài đặt cá nhân, các cột mã OTP, `token_version`), `scenarios`, `sessions`, `turns`, `feedback`, `errors`, `vocab_usage`, `recommendations`, `llm_calls`, `learning_items` (nội dung lộ trình ôn tập), `learning_progress` (tiến độ ôn tập), `study_days` (mỗi ngày có học một dòng), `prompt_versions`, `system_settings`, `admin_audit_log`. Chuỗi ngày học tính từ `study_days`, không lưu bộ đếm; không tính từ `learning_progress` vì bảng này chỉ giữ lần cập nhật cuối của mỗi bài. Phiên đọc tình huống từ bản chép `sessions.scenario_snapshot` và ghim hai phiên bản prompt lúc bắt đầu, nên sửa tình huống hay đổi prompt không ảnh hưởng phiên đang chạy và phiên cũ. Hồ sơ lỗi tính từ `errors`. File ghi âm lưu trên đĩa/storage, CSDL chỉ lưu đường dẫn. Đầu ra thô của LLM lưu JSONB.

**Luồng một lượt nói:**
1. App ghi âm → backend.
2. Whisper (Groq) → văn bản + timestamps; tính độ trôi chảy, lưu lượt nói. Bản ghi không có lời nói (im lặng, tiếng ồn, chạm nhầm nút) thì báo `no_speech`, không lưu lượt: Whisper vẫn bịa ra chữ trong các trường hợp này nên `stt.py` phải tự nhận ra.
3. Gọi **song song** 2 lần LLM:
   - **Nhập vai:** trả lời ngay, không sửa lỗi, hỏi lại khi mơ hồ/lạc đề ("Sorry, do you mean…?"), không bịa thông tin, đi theo các mốc của tình huống.
   - **Phân tích:** chấm 4 tiêu chí, trả JSON theo schema.
4. Nhập vai xong thì `POST /sessions/{id}/turns` trả ngay câu đã nhận dạng và lời đáp (app đọc bằng TTS), không chờ phân tích.
5. Phân tích xong: Pydantic kiểm tra JSON, lỗi thì thử lại (mỗi lời gọi chờ tối đa 12 giây, thử lại tối đa 2 lần, mọi lời gọi AI của một lượt dừng sau 28 giây); đúng thì lưu `feedback`, `errors`, `vocab_usage`. Hồ sơ lỗi tính từ `errors`.
6. App gọi `GET /turns/{id}/feedback` mỗi giây để lấy góp ý: 202 đang chấm, 200 có góp ý, 503 không chấm được (tối đa 30 giây). Mọi mô hình lỗi thì lượt vẫn lưu, gửi lại bằng `POST /turns/{id}/retry`, máy chủ chỉ gọi phần còn thiếu. Danh sách API ở SRS mục 6.3.

**Nguyên tắc:**
- Khóa API chỉ ở server (`.env`, có trong `.gitignore`); không bao giờ đặt trong app Flutter.
- Log máy chủ không có câu nói của người học và khóa API. Lỗi của thư viện HTTP và PostgreSQL chỉ ghi tên lỗi, vì nội dung lỗi có thể in cả khóa hoặc cả dòng dữ liệu.
- Gọi LLM qua một lớp trung gian có 2 hàm `reply()` (nhập vai) và `analyze()` (phân tích), mỗi hàm 3 cài đặt (Gemini/GPT/Claude); đổi mô hình bằng cấu hình.
- JWT mang `token_version` của tài khoản; đăng xuất, đổi mật khẩu, khóa tài khoản thì tăng 1 để mọi JWT cũ hết hiệu lực (đăng xuất ở một máy là đăng xuất mọi máy).
- Mã OTP và đăng nhập Google (sinh viên chốt 27/12/2026): email gửi thật bằng một Gmail riêng của WeeSay, mật khẩu ứng dụng để trong `.env`; SMS giả lập trên máy dev (mã hiện trong log máy chủ, chỉ máy dev được bật), nối SMS thật trước đợt người dùng thử ở sprint 11. Đăng nhập Google làm luôn trong PB-25: ứng dụng lấy ID token, máy chủ tự kiểm tra, không qua Firebase. Email Google trùng một tài khoản mật khẩu thì báo 409, không tự gộp, vì đăng ký không xác minh email. Lần đầu vào bằng Google thì hỏi tên hiển thị (điền sẵn tên từ Google) và xác nhận độ tuổi, bấm Tiếp tục mới tạo tài khoản. Tên gói của ứng dụng là `com.weesay.app`, đã khai báo với Google Cloud kèm SHA-1 của khóa ký; đổi tên gói hoặc khóa ký thì phải khai báo lại.
- Đổi CSDL: sửa `schema.sql`, chạy `test_schema.sql` (lệnh ghi ở đầu file), tạo lại CSDL dev (`docker compose down -v` rồi `docker compose up`; lệnh `down -v` xóa sạch dữ liệu nên chỉ dùng trên máy dev), chạy `Docs/so_do/ve_thiet_ke.py` để vẽ lại ERD, rồi sửa SRS mục 5.
- Lời gọi LLM hỏng nhanh (503, JSON sai) thì thử lại tối đa 2 lần rồi chuyển mô hình dự phòng; quá 12 giây chưa trả lời thì chuyển ngay, không thử lại (sinh viên chốt 27/12/2026, làm ở PB-41; thời gian chờ chỉnh được từ 5 đến 15 giây ở PB-46). Mọi mô hình hỏng thì **báo lỗi trung thực, không bao giờ trả kết quả giả**.
- Web quản trị (sinh viên chốt 27/12/2026): phiên hết hạn sau 30 phút không thao tác, danh sách 20 dòng mỗi trang, cảnh báo mô hình có tỉ lệ lỗi từ 1%, không có ô chỉnh temperature. PB-42..PB-45 và PB-47 làm một đợt ngày 28/12/2026 theo `Docs/superpowers/plans/2026-12-27-web-quan-tri.md`; PB-46 làm cùng PB-41. Xóa tình huống luôn là xóa mềm. Prompt nhập vai có đúng 6 biến, prompt phân tích không có biến; lưu prompt thiếu biến hoặc có biến lạ thì máy chủ từ chối (`prompt_problem()` ở `backend/app/prompts.py`).
- Ghi độ trễ, token, chi phí mỗi lần gọi vào `llm_calls`, kể cả lần hỏng. Giá mô hình ở `PRICES` trong `backend/app/llm.py`; đổi mô hình thì thêm giá, thiếu giá thì chi phí ghi 0 và log có nhắc.
- Fluency tính từ timestamps của Whisper (tốc độ nói, khoảng ngừng), không dùng AI. Sinh viên chốt 27/12/2026: tốc độ = số từ ÷ thời gian từ đầu từ thứ nhất tới hết từ cuối, câu dưới 5 từ thì để trống; ngừng dài = khoảng trống từ 1,0 giây trở lên giữa hai từ (Whisper bỏ mất khoảng lặng dưới khoảng 0,45 giây nên không đặt thấp hơn).
- Bảo mật: HTTPS, rate limit, OWASP Top 10 for LLM 2025 (LLM01 prompt injection, LLM02, LLM05, LLM07, LLM10).
- Dữ liệu cá nhân: tối thiểu hóa, xin đồng ý, cho xóa tài khoản (Luật 91/2025/QH15, NĐ 356/2025). Đăng ký cách nào cũng phải tự xác nhận từ đủ 16 tuổi hoặc cha mẹ, người giám hộ đã đồng ý; không hỏi ngày sinh vì không dùng tới (sinh viên chốt 27/12/2026; mốc 16 tuổi theo Điều 1 Luật Trẻ em 102/2016/QH13). Dữ liệu người dùng thật chỉ gửi qua gói trả phí, tới các bên nêu tên ở màn đồng ý: Groq (nhận dạng giọng nói), Google, OpenAI, Anthropic (tạo lời đáp và chấm); Gemini lỗi thì câu nói được gửi sang mô hình dự phòng (sinh viên chốt 27/12/2026). Đổi nhà cung cấp thì sửa cả FR-ACC-01 và `consent_screen.dart`. Khi so sánh 3 mô hình chỉ gửi dữ liệu thử nghiệm.

## 4 tiêu chí đánh giá

1. **Ngữ pháp:** đoạn sai → sửa tối thiểu, loại lỗi (`tense`, `article`, `sva`, `preposition`, `word_order`, `word_form`, `plural`, `other`), giải thích ngắn bằng tiếng Việt.
2. **Mức độ phù hợp với ngữ cảnh:** `relevant` / `partially_relevant` / `off_topic`.
3. **Từ vựng mục tiêu:** có dùng từ mục tiêu của tình huống không. Máy chủ tự so khớp trong câu (`used_vocab` ở `backend/app/analysis.py`), không lấy danh sách của LLM vì LLM kể cả từ không có trong câu.
4. **Độ trôi chảy:** từ timestamps, không dùng AI.

## Phản hồi và cá nhân hóa

- **Luôn chấm từng lượt** (chạy ngầm). **Hiển thị** theo 2 chế độ người học chọn:
  - chế độ luyện tập: sau mỗi câu hiện chấm xanh/vàng, bấm mới xem chi tiết; chấm vàng khi câu có ít nhất 1 lỗi ngữ pháp hoặc mức độ phù hợp khác `relevant`, còn chưa dùng từ mục tiêu hay nói chậm thì vẫn xanh (sinh viên chốt 27/12/2026);
  - chế độ mô phỏng thực tế: không hiện gì trong lúc nói.
- Tổng kết cuối hội thoại (cả 2 chế độ): điểm trung bình 4 tiêu chí, 3 lỗi lặp lại nhiều nhất, các mốc đã hoàn thành, các câu nên nói lại.
- Luật góp ý: tối đa 2–3 lỗi/lượt, ưu tiên lỗi làm sai nghĩa; không bắt lỗi câu đúng nhưng chưa hay; giọng khích lệ, nêu một điểm làm tốt.
- Cá nhân hóa: khảo sát đầu vào (trình độ A2–B2, mục tiêu, lĩnh vực, thời gian/ngày, điểm yếu tự nhận) → hồ sơ lỗi (vài phiên gần nhất, lỗi mới trọng số cao hơn) → **luật gợi ý rule-based** (hợp trình độ + mục tiêu + luyện đúng loại lỗi hay sai nhất + chưa làm gần đây), **hiện lý do gợi ý**; điểm cao ổn định 3 phiên → gợi ý lên trình độ.

## Prompt

- Cấu trúc: vai trò, ngữ cảnh tình huống, nhiệm vụ, luật, ví dụ few-shot, định dạng đầu ra, delimiters.
- Structured output theo JSON Schema + Pydantic. So sánh zero-shot và few-shot (ablation).

## Dữ liệu và đánh giá (chương 4)

- 15 tình huống (nhà hàng, khách sạn, sân bay, phỏng vấn, công việc…), mỗi tình huống có mục tiêu, từ vựng mục tiêu, các mốc hội thoại, nhãn loại lỗi hay gặp.
- 600–800 câu có nhãn: thu thật qua Google Form + dữ liệu AI tạo đã duyệt + câu làm sai theo luật. JFLEG là tập kiểm tra bổ sung riêng. `Docs/Response_evaluation_samples_300.xlsx` là bản nháp 300 câu, nhãn chưa duyệt.
- Chia **dev ~20% / test ~80%**. Chỉ chỉnh prompt trên dev; few-shot lấy 2–3 ví dụ từ dev; không đưa tập test vào prompt.
- Luật gán nhãn: câu cụt tự nhiên của văn nói là đúng; sửa tối thiểu; bỏ qua chính tả, viết hoa, dấu câu. Người thứ 2 gán ~100 câu → Cohen's kappa.
- Giọng nói: ~100 câu tự ghi có cài lỗi + L2-ARCTIC (4 người giọng Việt) → WER và tỉ lệ giữ nguyên lỗi (Whisper có "sửa hộ" không).
- Baseline: LanguageTool (ngữ pháp); Sentence Transformers + ngưỡng (mức độ phù hợp); so khớp chính xác vs spaCy lemma (từ vựng). Ngữ pháp so 3 cấu hình: LanguageTool / LLM không ngữ cảnh / LLM có ngữ cảnh; báo cáo riêng lỗi phụ thuộc ngữ cảnh.
- Độ đo: P/R/F1, F0.5, Accuracy, Macro-F1, kappa, QWK; độ trễ p50/p95; độ ổn định (lặp 5 lần); tỉ lệ JSON lỗi; chi phí/1.000 lượt. Tùy chọn McNemar/bootstrap.
- So sánh 3 mô hình: cùng prompt, schema, few-shot, bộ test; temperature để mức mặc định của từng mô hình, không gửi (sinh viên chốt 27/12/2026, vì Google và Anthropic khuyên không dùng tham số này); công sức chỉnh prompt như nhau; khóa phiên bản, ghi ngày chạy. Nhập vai chỉ so định tính.
- Người dùng: SUS 10–15 người + mức độ ưa thích 2 chế độ phản hồi (mục 4.6).

## Kế hoạch theo đề cương

Lịch sprint chi tiết (12 sprint, 01/12/2026 – 09/05/2027) nằm ở tab Sprint của Google Sheet. Bảng dưới là kế hoạch tổng trong đề cương.

| # | Thời gian | Nội dung |
|---|---|---|
| 1 | 01/12–20/12/2026 | Tìm hiểu LLM, prompting, Whisper, Python/FastAPI; khảo sát ELSA, Duolingo |
| 2 | 21/12/2026–03/01/2027 | BPMN, phân tích yêu cầu, kiến trúc, use case, CSDL, JSON Schema |
| 3 | 04/01–17/01 | 15 tình huống, prompt v1, hướng dẫn gán nhãn |
| 4 | 18/01–04/02 | Backend FastAPI, Whisper, Gemini qua lớp trung gian, timeout/retry |
| 5 | 05/02–28/02 | App MVP (2 chế độ, tổng kết), triển khai thử Docker |
| 6 | 01/03–14/03 | Thu thập + gán nhãn (thu song song từ tháng 2), kappa |
| 7 | 15/03–28/03 | Hồ sơ lỗi, gợi ý; tích hợp GPT, Claude, dự phòng |
| 8 | 29/03–11/04 | Web quản trị |
| 9 | 12/04–18/04 | Rà soát bảo mật, hoàn thiện triển khai |
| 10 | 19/04–28/04 | Thực nghiệm: baseline, zero/few-shot, 3 mô hình, WER, độ trễ, ổn định, chi phí |
| 11 | 29/04–04/05 | Người dùng thử 2 chế độ, SUS, sửa lỗi |
| 12 | 05/05–09/05 | Hoàn thiện báo cáo, slide, demo |

## Việc còn mở trong đề cương (cập nhật 09/12/2026)

- Đã bổ sung mục Docker (`1.2.5` và `4.1.1–4.1.3`), đổi tên mục `3.3` thành `"Tích hợp các mô hình LLM và cơ chế dự phòng"`, sửa `"roleplay"` viết thường và đồng nhất ô chữ ký `"GIẢNG VIÊN HƯỚNG DẪN"` trong `Docs/Ha_Anh_Quan_15.docx`.
- Còn chờ GVHD chốt giữ hay bỏ câu `"không huấn luyện hay tinh chỉnh mô hình"` và dòng `"Mã số: 748.02.01"` ở bìa, và duyệt bản đề cương cuối (`PB-01`).

## Quản lý dữ liệu nội dung (chốt 11/12/2026)

- **Tình huống:** soạn và sửa trên web quản trị (UR-20).
- **Lộ trình ôn tập (từ vựng, ngữ pháp, IPA):** soạn trên Google Sheet "Nội dung lộ trình ôn tập WeeSay": https://docs.google.com/spreadsheets/d/1JVF0djZq_iGK9jow2_CDyd-4tOl56j7ohF_CCTEndgA/edit (tab đang dùng: Hướng dẫn, Bài từ vựng, Từ vựng, Chủ điểm ngữ pháp, Ví dụ ngữ pháp, Âm IPA; 3 tab "(cũ)" theo cấu trúc bộ → bài → từ đã ẩn). Từ 25/12/2026 từ vựng có 28 bài, 435 từ: A1 6/92, A2 3/48, B1 7/109, B2 12/186; 16 bài mới (253 từ) chọn từ danh sách TL-18 "Từ vựng B2-C2 & TOEIC 600", chỉ lấy từ A2–B2, câu ví dụ viết mới, không chép câu gốc của TL-18; cột Nguồn và Duyệt theo dõi từng bài. Từ 27/12/2026 ngữ pháp có 48 chủ điểm (8 mỗi cấp A1–C2, là mức tối thiểu đã chốt) và 96 câu ví dụ; cột Nguồn ghi trang đã đối chiếu, tóm tắt và câu ví dụ tự viết; British Council không có danh mục C2 nên 5 chủ điểm C2 mới lấy từ danh mục C1, cấp độ tự xếp. Tải 4 tab Bài từ vựng, Từ vựng, Chủ điểm ngữ pháp, Ví dụ ngữ pháp ra `backend/seed/` (`bai_tu_vung.csv`, `tu_vung.csv`, `chu_diem_ngu_phap.csv`, `vi_du_ngu_phap.csv`) rồi chạy `python backend/import_learning.py`: script kiểm tra (thiếu trường, trùng mã, mã trỏ sai, trùng từ hoặc trùng nghĩa, câu ví dụ thiếu từ, bài ngoài 15–20 từ, loại lỗi lạ, chủ điểm dưới 2 ví dụ, cấp dưới 8 chủ điểm), có lỗi thì không ghi gì, sạch thì ghi phần từ vựng và ngữ pháp vào `learning_path.json` của app; `--selftest` kiểm tra chính script. Khi có backend thì thêm bước upsert theo mã vào `learning_items`. Không sửa tay phần từ vựng và ngữ pháp trong `learning_path.json`. Bài dùng biểu tượng mới thì thêm vào `Labels.lessonIcons`. V1 không có màn quản trị cho nội dung này (FR-LRN-09).
- Mã cố định, không đổi khi đã dùng (tiến độ người học trỏ tới mã); không xóa bài/chủ điểm, đổi trạng thái thành "Ngừng dùng"; thêm bài mới vào cuối cấp độ. Thay đổi chỉ áp dụng từ lúc nạp, không sửa tiến độ cũ.
- Dữ liệu người dùng (phiên, lỗi, tiến độ) chỉ nằm trong CSDL; dữ liệu thử nghiệm chương 4 nằm trong `experiments/`.

## Quy tắc viết tài liệu

- Chỉ viết hoa tên riêng và chữ đầu câu; tên chế độ, tính năng, thuật ngữ viết thường ("chế độ luyện tập", "roleplay", "video call").
- Không chê sản phẩm thương mại (ELSA, Duolingo): không nhận xét độ chính xác của họ; phản hồi cuối hội thoại là lựa chọn thiết kế, không phải hạn chế. Hạn chế chỉ nói ở mức công nghệ LLM/STT chung, có dẫn chứng.
- Định vị: không nhằm tốt hơn ELSA; là hệ thống nhỏ hơn nhưng được đo lường và minh bạch (phản hồi từng lượt tùy chọn, tiêu chí phù hợp ngữ cảnh, công bố độ chính xác, kiểm tra riêng giọng Việt, cá nhân hóa có lý do).
- Tách tài liệu theo loại thông tin: URD chỉ ghi người dùng cần gì (ngôn ngữ nghiệp vụ, không con số kỹ thuật, không tên công nghệ); SRS ghi hệ thống phải làm chính xác gì (tham số, quy tắc, dữ liệu, giao diện ngoài, NFR đo được); tiến độ và trạng thái triển khai chỉ ghi ở Google Sheet và `PROGRESS.md`, không ghi vào URD/SRS.
- Không nói "train AI". Dùng LLM qua API + prompting; dữ liệu dùng để **đánh giá**, không để huấn luyện.
- Định dạng văn bản theo `Docs/Đề cương chi tiết Mẫu.docx` (đề tài khác, chỉ lấy định dạng): A4, lề T2/B2/L3/R1,5 cm, Times New Roman 14, giãn dòng 1,3, căn đều.

## Cấu trúc repo

- `prototype/`: spec cho Antigravity dựng prototype giao diện Flutter với dữ liệu mock (`spec/PROTOTYPE.md`, 3 file JSON, `.agent/rules/project.md`); `HUONG_DAN.md` là các prompt theo từng bước.
- `prototype/app/` (từ 28/12/2026 tài khoản, khảo sát, tình huống, luyện nói, tổng kết và lịch sử phiên chạy với máy chủ thật: màn hình gọi `MockRepository`, lớp này gọi `lib/data/api.dart`; ghi âm ở `lib/data/recorder.dart`, dùng gói `record`; phiên giữ trong secure storage, địa chỉ máy chủ đổi bằng `--dart-define=API_URL=…`, bài kiểm tra dùng `test/fake_server.dart`; tab Củng cố vẫn đọc nội dung trong ứng dụng; hồ sơ lỗi và xu hướng lỗi để trống tới PB-39; web quản trị cũng chạy với máy chủ thật từ 28/12/2026; nút Google chỉ hiện trên Android): các màn app người học dựng theo wireframe Figma (10/12/2026 xong đủ 4 section `ONB`, `HOME`, `PRAC`, `ACC`, mã màn ghi trong doc comment từng file `lib/screens/`): khảo sát 5 bước, khung 4 tab Luyện nói / Củng cố / Lịch sử / Hồ sơ (`main_shell.dart`; đổi tên 10/12/2026, tab Luyện nói là màn chính cũ), tab Củng cố (tiêu đề "Củng cố kiến thức", tức lộ trình ôn tập) 3 tab con (từ vựng A1–B2, ngữ pháp A1–C2, IPA; nội dung ở `assets/mock/learning_path.json`; phần từ vựng làm lại 25/12/2026 theo `Docs/superpowers/specs/2026-12-25-lo-trinh-tu-vung-design.md`: mỗi trình độ là con đường qua đồng cỏ `lib/screens/vocab_path_screen.dart`, mỗi bài một chủ đề 15–20 từ có 3 bước Học thẻ → Luyện tập, Nghe viết ở `lib/screens/vocab_step_screens.dart`, luyện tập đúng từ 80% mới mở bài sau, luật ở `lib/models/learning.dart`; nút nói trên thẻ dùng dịch vụ nhận giọng nói của máy qua `lib/data/speech.dart`, chỉ so từ nghe được, không chấm phát âm; nút nghe đọc bằng giọng của máy qua `lib/data/tts.dart`, tốc độ theo Cài đặt; tiến độ ôn tập và chuỗi ngày học lưu trên máy bằng `shared_preferences` cho đến khi có backend), chuỗi ngày học, Cài đặt và Đăng xuất trong Hồ sơ, trang chủ thường/người mới/đang tải + hộp thoại lên trình độ, chi tiết tình huống, đồng ý xử lý dữ liệu (hỏi một lần ngay sau khảo sát lần đầu), hội thoại 2 chế độ + góp ý chi tiết (bottom sheet), tổng kết, lịch sử (bấm phiên cũ mở lại tổng kết, FR-SUM-05), hồ sơ + xóa tài khoản. Bố cục gọn (10/12/2026, design doc `Docs/superpowers/specs/2026-12-10-bo-cuc-gon-design.md`): widget chung ở `lib/screens/common_widgets.dart` (`SectionGroup`/`GroupTile` khối nhóm, `HeroCard` thẻ chính có linh vật động ló đầu – vẫy một lần khi vào tab, `LevelPill` viên thuốc theo trình độ, `StatPill`, `PillTabs`), thanh điều hướng nổi; phông cả app là Nunito (`assets/fonts/`, giấy phép OFL, từ 25/12/2026); mèo đủ thân ở `assets/mascot/`; màu primary `#1E7E47` theo rà soát WCAG `Docs/Ra_soat_giao_dien_WeeSay.md`. nhãn tiếng Việt cho mã dữ liệu ở `lib/models/labels.dart`. Xem trên trình duyệt: `flutter build web` rồi chạy cấu hình `weesay-web` trong `.claude/launch.json`. Cụm màn xác thực **WeeSay** (màn chào mừng khi đã lưu phiên – UR-27, Đăng nhập, Đăng ký, Quên mật khẩu OTP 6 số đếm ngược 180s, Đổi mật khẩu) hỗ trợ **Email, số điện thoại (`+84` / SMS OTP mock `123456`) và Google**, kèm linh vật mèo tốt nghiệp tương tác (`16/16` widget test pass). Toàn bộ chữ giao diện là tiếng Việt (chốt 10/12/2026). File Figma https://www.figma.com/design/TSfKMIgJf5YuuRQGrnnFB5 có 3 trang: `01 Thiết kế hệ thống` (biến màu, kiểu chữ, biểu tượng, component hi-fi khớp code), `02 Wireframe` (43 khung chia 6 section theo luồng `AUTH`, `ONB`, `HOME`, `PRAC`, `ACC`, `ADM` web quản trị; mã màn dạng `AUTH-01`, trạng thái của màn thêm hậu tố chữ như `PRAC-03a`), `03 Mockup` (52 màn app hi-fi, 7 section `AUTH`, `ONB`, `HOME`, `PRAC`, `PRAC` trạng thái, `LEARN` tab Củng cố, `ACC`; thêm mã `HOME-03`, `PRAC-03f`, `LEARN-01..06a`, `ACC-01b`, `ACC-02a`, `ACC-04` Cài đặt, `ACC-05` chuỗi ngày học; có liên kết bấm thử, điểm bắt đầu AUTH-01 và AUTH-02). Từ 25/12/2026 trang 01 và 03 dùng phông Nunito, trang 01 có thêm khung `Component lộ trình từ vựng`; các khung từ vựng `LEARN-02..06a` vẽ ngày 26/12/2026 bằng plugin `experiments/pb62_figma_vocab/` chạy trong Figma desktop; app đổi thì sửa `code.js` rồi chạy lại (vẽ đè 12 khung này, không tốn lượt gọi MCP). Web quản trị (dựng 11/12/2026, nối máy chủ thật 28/12/2026): cùng project, điểm vào riêng `lib/main_admin.dart`, code ở `lib/admin/` (`admin_api.dart` mọi lời gọi `/admin/...` và kiểu dữ liệu, `admin_widgets.dart` widget chung như `AdminLoader`, `AdminTable`, `PagerBar`, `save_file.dart` tải tệp về máy; `admin_data.dart` chỉ còn tên mô hình và dữ liệu mẫu của trang cấu hình mô hình, trang này chưa có trong menu cho tới PB-46; bài kiểm tra `test/admin_test.dart` dùng `test/fake_admin_server.dart`; `admin_shell.dart` đăng nhập ADM-01 dùng lại `AuthScaffold` linh vật và khung menu trái, thu thành cột biểu tượng khi cửa sổ < 1100px; 7 trang ADM-02 Tổng quan, ADM-03 Tình huống (+03a form), ADM-04 Người dùng, ADM-05 Phiên luyện (+05a chi tiết, JSON thô, đánh dấu góp ý sai), ADM-06 Theo dõi AI (xuất CSV tải tệp về máy), ADM-07 Cấu hình mô hình, ADM-08 Prompt theo phiên bản; phủ UR-20..UR-26). Xem: `flutter build web -t lib/main_admin.dart -o build/admin_web` rồi chạy cấu hình `weesay-admin-web` (cổng 8766). Mockup Figma web quản trị (11/12/2026): trang `03 Mockup`, 2 section `ADM · Web quản trị (1)` và `(2)`, 12 khung 1440×900 (`ADM-01..08`, thêm `ADM-03a`, `ADM-04a` xác nhận xóa, `ADM-05a`, `ADM-06a` xuất CSV), dùng component `admin/Mục menu`, `admin/Nhãn trạng thái` và 17 biểu tượng mới ở trang 01; có liên kết bấm thử, điểm bắt đầu "WeeSay – web quản trị". Wireframe low-fi web quản trị: section `ADM · Web quản trị` ở trang `02 Wireframe`, cùng 12 mã màn, mỗi màn ghi mã UR/FR-ADM. Kiểm tra: `flutter analyze` và `flutter test` trong `prototype/app/`.
- `Docs/URD_WeeSay.docx` (v1.7): tài liệu đặc tả yêu cầu người dùng (`UR-01..UR-34`; UR-28..UR-34 bổ sung 10/12/2026: chuỗi ngày học, lộ trình ôn tập, lịch sử bài ôn, cài đặt, đăng xuất, NFR mức người dùng, mở rộng `EXT-01..EXT-07`, ma trận truy vết UR → nguồn), chuẩn định dạng KMA.
- `Docs/SRS_WeeSay.docx` (v0.12): đặc tả yêu cầu phần mềm theo ISO/IEC/IEEE 29148 rút gọn. Đã điền FR cho UR-01..UR-34 (`FR-AUTH`, `FR-ACC`, `FR-SURV`, `FR-REC`, `FR-SCN`, `FR-CONV`, `FR-EVAL`, `FR-FB`, `FR-SUM`, mục 3.10 web quản trị `FR-ADM-01..32`, mục 3.11 `FR-STRK`, mục 3.12 `FR-LRN`), `NFR-01..NFR-13` (có mức ưu tiên, chỉ số đo), kiến trúc (sơ đồ thành phần ở mục 2.1), tác nhân, biểu đồ use case, đặc tả `UC-L01..UC-L17` và `UC-A01..UC-A08`, 6 biểu đồ tuần tự `SD-01..SD-06` (mã use case: `UC-A` quản trị viên, `UC-L` người học), mục 5 gồm 4 ERD và từ điển dữ liệu 15 bảng, mục 6.3 gồm 48 API, phụ lục A là JSON Schema kết quả phân tích, ma trận UR → FR → UC. Chỉ có đề mục: phụ lục B (15 tình huống). Tham số chưa chốt ghi "(chưa chốt)".
- `Docs/Bao_cao_DATN.docx`: file báo cáo đồ án, khung theo đề cương; đã viết đủ chương 1 và các mục 2.1, 2.2.2, 2.3–2.7, 2.9. Các phần khác viết dần vào đây.
- `Docs/so_do/`: sơ đồ BPMN, use case, tuần tự, thành phần, ERD (`.png`, `.svg`, `.bpmn`), sinh bằng `ve_bpmn.py`, `ve_uml.py`, `ve_thiet_ke.py` (sơ đồ thành phần và 4 ERD, đọc thẳng `backend/db/schema.sql`); sửa sơ đồ thì sửa script rồi chạy lại. `Docs/Ma_tran_truy_vet_WeeSay.xlsx`: ma trận UR → FR → UC → PB → ca kiểm thử (99 ca). `Docs/Kiem_chung_prototype_PB16.docx`: bộ kiểm chứng yêu cầu bằng prototype (phiếu đã điền không đưa lên git).
- `compose.yaml` (thư mục gốc, PB-24): `docker compose up` chạy `backend` (http://127.0.0.1:8000/docs) và `db` cho máy dev; khóa API đọc từ `.env`; bản ghi âm nằm ở volume `recordings`; `SMS_TO_LOG` (mã SMS hiện trong log) và `WEB_ORIGINS` (trang web được gọi API) chỉ đặt cho máy dev. `languagetool` và `admin-web` thêm khi làm tới. Đặt `API_BIND=0.0.0.0` trong `.env` thì máy khác cùng mạng Wi-Fi gọi được máy chủ dev (để thử trên iPhone), không đặt thì chỉ máy này gọi được.
- `.github/workflows/ios.yml`: build bản iOS trên máy Mac của GitHub, vì máy dev là Windows; ra `WeeSay.ipa` chưa ký. Tự chạy khi đổi `prototype/app/ios/` hoặc `pubspec`, muốn bản gọi được máy chủ thì bấm Run workflow, điền địa chỉ và chọn loại máy Mac (mặc định Intel vì máy ARM hay hết chỗ). Phiên bản Flutter ghi trong tệp này phải trùng máy dev. Cách ký và cài: `backend/README.md` mục "Chạy trên iPhone".
- `backend/`: cách chạy, giải thích từng phần và bảng xử lý lỗi ở `backend/README.md`. `app/main.py` tạo ứng dụng và `/health`, `app/db.py` là nhóm kết nối CSDL (`Db`), `app/errors.py` đưa mọi lỗi về dạng `{code, message_vi}` (`ApiError`); mỗi nhóm nghiệp vụ thêm một tệp router trong `app/`, API nào cũng khai báo `user: CurrentUser` (`app/auth.py`, phát hành và kiểm tra JWT). PB-25: `app/account.py` (đăng ký, đăng nhập, Google, OTP, đặt lại mật khẩu, đăng xuất, `GET /me`, `PUT /me/consent`; PB-29 thêm `PUT /me/survey`), thiết kế ở `Docs/superpowers/specs/2026-12-27-dang-nhap-design.md`. PB-30: `app/scenarios.py` (danh sách, chi tiết tình huống đang hiển thị, không gửi `ai_facts`). PB-33, PB-34: `app/summary.py` (kết thúc phiên, tổng kết, lịch sử; điểm tính từ góp ý đã lưu, không gọi AI; bốn hằng số quy đổi điểm ở đầu tệp, chờ sinh viên chốt). PB-42..PB-45, PB-47: `app/admin.py` (đăng nhập quản trị, tình huống, người dùng, đánh dấu góp ý sai, prompt; thao tác ghi nào cũng gọi `audit()`), `app/admin_stats.py` (tổng quan, phiên luyện, theo dõi AI, CSV), API nào cũng khai báo `admin: CurrentAdmin`; tạo quản trị viên và nạp dữ liệu mẫu (`tests/sample_data.py`) theo `backend/README.md` mục "Web quản trị". PB-26, PB-27: `app/conversation.py` (bắt đầu phiên, gửi lượt nói, lấy góp ý, gửi lại lượt hỏng; việc đang chạy giữ trong bộ nhớ nên chỉ chạy một tiến trình máy chủ), `app/stt.py` (Whisper), `app/llm.py` (lớp trung gian `reply()`, `analyze()`, thử lại, ghi `llm_calls`), `app/prompts.py` (nguồn của hai prompt), `app/seed.py` (nạp 15 tình huống và hai prompt lúc máy chủ bật, không đè bản đã sửa trong CSDL, nên đổi prompt hoặc tình huống trong mã thì phải tạo lại CSDL dev). Kiểm tra bằng `docker compose exec backend python tests/test_api.py` , `tests/test_account.py` (hộp thư và khóa Google giả), `tests/test_conversation.py` (AI giả) và `tests/test_admin.py` (web quản trị trên dữ liệu mẫu); ba tệp sau dùng CSDL riêng, không gửi thư, không tốn lượt gọi. `app/analysis.py` là nguồn duy nhất của schema phân tích (`AnalysisResult`, `check_against_input()` chặn thông tin bịa, `json_schema()` gửi cho LLM và lưu ra `analysis_schema.json`) và chứa phần máy chủ tự tính (`used_vocab()`, `fluency()` của PB-28), kiểm tra bằng `python backend/tests/test_analysis.py`; `db/schema.sql` và `db/test_schema.sql` (chạy trên image `postgres:16`); `import_learning.py` và `seed/` cho nội dung ôn tập.
- `Docs/Khao_sat_nguoi_hoc_PB07.xlsx`: bảng hỏi khảo sát người học; Google Form dựng theo file này (chủ sở hữu qanqan1232k3, triqan.forwork có quyền sửa): https://docs.google.com/forms/d/1tXWloA7-yhHZIPoiFh4VVNgvRaGs5meYnwM4VUDkWdQ/edit. `experiments/pb07_survey_form/`: `xlsx2gs.py` sinh `create_form.gs` (Apps Script tạo lại form, chưa chạy thật; dùng làm bản đối chiếu nội dung). `Docs/Tu_hoc_FastAPI_PB10.docx`: tài liệu tự học FastAPI kèm bài tập. `Docs/Ke_hoach_du_lieu.md`: kế hoạch dữ liệu đánh giá và nội dung (nguồn, số câu, cân bằng nhãn, chia dev/test, bộ dữ liệu công khai kèm license); script cài lỗi theo luật ở `experiments/pb36_error_injection/`. `Docs/Tinh_huong_15.md`: 15 tình huống v1 (chốt 14/12/2026, PB-20): 3 mục tiêu `travel`/`interview`/`work` × 5, trình độ A2/B1/B2 mỗi cấp 5, mỗi tình huống có vai, câu mở đầu, từ vựng mục tiêu, mốc, 3 loại lỗi hay gặp, thông tin AI được dùng (để AI không bịa); bảng đổi mã từ file nháp 300 câu. JSON tình huống (có thêm `ai_facts`) sinh từ file này bằng `experiments/pb20_scenarios/md2json.py` ra 3 bản giống hệt nhau: `prototype/app/assets/mock/scenarios.json`, `prototype/spec/scenarios.json`, `backend/seed/scenarios.json` (lệnh ghi ở đầu script). Prompt v1 (PB-21): nguồn là `backend/app/prompts.py` (nhập vai + phân tích, 3 ví dụ few-shot từ dev); bộ thử ở `experiments/pb21_prompt_v1/`: `prompts.py` và `schema.py` (chỉ nạp lại từ `backend/app/`), `run.py` (chấm tập dev qua Gemini, cờ `--zero-shot`, `--no-context`, `--dry-run`; `chat` để nói thử), `test_prompts.py` (kiểm tra không cần API).

## Quy trình

- Máy thử mặc định của ứng dụng là máy ảo Pixel 7 (sinh viên chốt 27/12/2026): `Pixel_7_Google` (Android 37, có Play Store). `Pixel_7-mayao` (Android 34) không đăng nhập Google được vì dịch vụ Google quá cũ, dùng để thử lại trên Android 34 khi cần.
- Làm theo Scrum một người (sinh viên vừa là BA/PO vừa là dev, cô là bên liên quan chính): sprint 2 tuần, sprint 0 = 27–30/11/2026, sprint 1 bắt đầu 01/12/2026, sprint 12 kết thúc 09/05/2027. Ưu tiên MoSCoW, story point 1/2/3/5/8/13.
- Sinh viên muốn theo hướng BA sau này: giai đoạn khảo sát và phân tích yêu cầu cần làm kỹ, sản phẩm BA (bên liên quan, BPMN, use case, user story + tiêu chí chấp nhận, ma trận truy vết) là trọng tâm.
- Việc có mục tiêu "tự học" (ví dụ PB-10 học FastAPI) là việc của sinh viên: agent chỉ giải thích, gợi ý hoặc chấm bài, không làm thay.

## Cách làm việc

- Trả lời bằng tiếng Việt.
- Sinh viên mới học Python/FastAPI và Flutter: giải thích ngắn gọn lý do khi viết code để tự hiểu hệ thống (cần khi bảo vệ).
- Cập nhật file này khi có quyết định mới (Claude Code giữ file này; agent khác ghi đề xuất vào `PROGRESS.md`).
