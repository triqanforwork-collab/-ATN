# Tổng hợp nghiên cứu và quyết định đồ án (từ Claude chat, cập nhật 13/11/2026)

Đề tài số 15: **Xây dựng ứng dụng luyện hội thoại tiếng Anh sử dụng AI với cơ chế đánh giá và phản hồi cá nhân hóa**
Sinh viên: Hà Anh Quân, lớp CT7C, Học viện Kỹ thuật Mật mã. Giảng viên hướng dẫn: ThS. Thái Thị Thanh Vân.
Thời gian: 01/12/2026 → 09/05/2027. Đề cương mới nhất: `Ha_Anh_Quan_15.docx`.

## Quy tắc viết tài liệu

- Không viết hoa tùy tiện: chỉ viết hoa tên riêng và chữ đầu câu; tên chế độ, tính năng, thuật ngữ viết thường (ví dụ "chế độ luyện tập", "chế độ mô phỏng thực tế", "roleplay", "video call").
- Không chê sản phẩm thương mại (ELSA, Duolingo): không nhận xét về độ chính xác của họ, không nói phản hồi cuối hội thoại là hạn chế (đó là lựa chọn thiết kế có chủ đích). Hạn chế chỉ nói ở mức công nghệ LLM/STT nói chung, có tài liệu dẫn chứng.
- Không nói "train AI". Dùng LLM qua API + kỹ thuật prompting; bộ dữ liệu dùng để **đánh giá** (như đề thi), không phải để huấn luyện.

## Các quyết định đã chốt

### Phạm vi sản phẩm (cô chốt 06/11/2026)
- 1 ứng dụng di động cho người học + 1 web quản trị, cùng mã nguồn Flutter (web quản trị = Flutter web, phân quyền admin).
- Web quản trị:
  - Bắt buộc: quản lý tình huống, quản lý người dùng, thống kê tổng quan.
  - Nên có: xem lại phiên luyện, theo dõi AI (độ trễ, lỗi, chi phí từ bảng `llm_calls`), xuất CSV, cấu hình mô hình mặc định và mô hình dự phòng.
  - Mở rộng: quản lý prompt, đánh dấu góp ý sai.

### Công nghệ
- Frontend: Flutter (Android, iOS, web quản trị). TTS: `flutter_tts`.
- Backend: Python + FastAPI, Pydantic kiểm tra JSON, JWT, mật khẩu băm bcrypt/argon2.
- CSDL: PostgreSQL. Bảng: `users`, `scenarios`, `sessions`, `turns`, `feedback`, `errors`, `vocab_usage`, `recommendations`, `llm_calls`. Hồ sơ lỗi tính từ `errors`. File ghi âm lưu trên đĩa/storage, CSDL chỉ lưu đường dẫn. Đầu ra thô của LLM lưu JSONB.
- STT: Whisper large-v3-turbo qua Groq API (có word timestamps để tính độ trôi chảy).
- LLM chính: Gemini 3.1 Flash-Lite qua Gemini API.
- So sánh 3 mô hình (thống nhất với cô 12/11/2026): Gemini 3.1 Flash-Lite, GPT-6 Luna (OpenAI), Claude Haiku 5.5 (Anthropic) — cùng phân khúc giá rẻ (~0,10–0,125 USD/1M token vào, ~0,5–0,75 USD/1M token ra). Mục đích: **chọn mô hình cho sản phẩm dựa trên số liệu + làm mô hình dự phòng khi mô hình chính lỗi** (không phải "nghiên cứu so sánh" thuần). Code qua một lớp trung gian `analyze(câu_nói, ngữ_cảnh)` có 3 cài đặt. OpenAI và Anthropic không có gói miễn phí, cần nạp trước (~5 USD mỗi bên).
- Docker + Docker Compose: `backend`, `db` (postgres:16), `languagetool` (erikvl87/languagetool), `admin-web` (nginx). Triển khai thử từ tháng 2. Máy chủ: Azure for Students (100 USD credit), hoặc Hetzner CX22 ~5,6 USD/tháng, VPS Việt Nam ~360k/tháng.
- Chi phí API ước tính: ~10–20 USD cho Gemini + ~10–20 USD cho phần so sánh 3 mô hình.
- Không fine-tune LLM. (Chỉ khi cô yêu cầu mới làm phương án phụ: fine-tune một bộ phân loại nhỏ cho tiêu chí mức độ phù hợp.)

### Luồng một lượt nói
1. App ghi âm → gửi backend.
2. Backend gọi Whisper (Groq) → văn bản + timestamps.
3. Gọi song song 2 lần LLM:
   - **Nhập vai**: trả lời ngay, không sửa lỗi, hỏi lại khi người học nói mơ hồ hoặc lạc đề ("Sorry, do you mean…?"), không bịa thông tin, đi theo các mốc của tình huống.
   - **Phân tích**: chấm 4 tiêu chí, trả JSON theo schema.
4. Pydantic kiểm tra JSON; lỗi thì thử lại.
5. Lưu CSDL, cập nhật hồ sơ lỗi.
6. Trả về app: lời đáp nhập vai (đọc bằng TTS) + kết quả phân tích.

### 4 tiêu chí đánh giá
1. Ngữ pháp: đoạn sai → sửa, loại lỗi (tense, article, sva, preposition, word_order, word_form, plural, other), giải thích ngắn bằng tiếng Việt.
2. Mức độ phù hợp với ngữ cảnh: relevant / partially_relevant / off_topic.
3. Từ vựng mục tiêu: có dùng từ mục tiêu của tình huống không.
4. Độ trôi chảy: tính từ timestamps của Whisper (tốc độ nói, khoảng ngừng), không dùng AI.

### Cơ chế phản hồi (chốt 12/11/2026)
- **Chấm**: luôn chấm từng lượt, chạy ngầm (cần cho hồ sơ lỗi, thống kê, đo độ chính xác).
- **Hiển thị**: 2 chế độ người học tự chọn:
  - chế độ luyện tập: sau mỗi câu hiện chấm xanh/vàng, bấm vào mới xem chi tiết;
  - chế độ mô phỏng thực tế: không hiện gì trong lúc nói (giống ELSA, Duolingo).
- **Tổng kết cuối hội thoại** (cả 2 chế độ): điểm trung bình 4 tiêu chí, 3 lỗi lặp lại nhiều nhất, các mốc tình huống đã hoàn thành, các câu nên nói lại.
- Luật phản hồi: tối đa 2–3 lỗi mỗi lượt, ưu tiên lỗi làm sai nghĩa; không bắt lỗi câu đúng nhưng chưa hay; giọng khích lệ, nêu một điểm làm tốt.
- Lý do ELSA/Duolingo phản hồi cuối hội thoại: không cắt mạch nói, giảm áp lực, có tiêu chí cần nhìn cả cuộc hội thoại, chi phí thấp. Nghiên cứu về sửa lỗi ngay và sửa lỗi sau cho kết quả không thống nhất → đây là lựa chọn thiết kế.
- Khi người dùng thử: cho dùng cả 2 chế độ, hỏi thích chế độ nào (đưa vào mục 4.6).

### Cá nhân hóa
1. Hồ sơ ban đầu từ khảo sát đầu vào (ý tưởng từ ELSA): trình độ A2–B2, mục tiêu (du lịch, phỏng vấn, công việc), lĩnh vực, thời gian/ngày, điểm yếu tự nhận → giải quyết cold start.
2. Hồ sơ lỗi: đếm lỗi theo loại trong vài phiên gần nhất, lỗi mới có trọng số cao hơn.
3. Luật gợi ý (rule-based, không dùng AI): mỗi tình huống gắn nhãn loại lỗi nó hay làm người học mắc (admin nhập); chọn tình huống hợp trình độ + mục tiêu + luyện đúng loại lỗi hay sai nhất + chưa làm gần đây; **hiện lý do gợi ý** (cá nhân hóa minh bạch); điểm cao ổn định 3 phiên → gợi ý lên trình độ.
4. Kiểm chứng bằng người học giả lập (mục 4.6).

### Thiết kế prompt
- Cấu trúc: vai trò, ngữ cảnh tình huống, nhiệm vụ, luật, ví dụ few-shot, định dạng đầu ra, delimiters.
- Structured output theo JSON Schema + Pydantic validation.
- So sánh zero-shot và few-shot (ablation).
- Kiểm soát lỗi: timeout, thử lại tối đa 2 lần, chuyển mô hình dự phòng hoặc thông báo lỗi trung thực (không bao giờ trả câu giả), ghi log độ trễ/token/chi phí vào `llm_calls`.

### Bảo mật và dữ liệu cá nhân
- Khóa API chỉ ở server (`.env`, `.gitignore`), HTTPS, rate limit.
- OWASP Top 10 for LLM Applications 2025: LLM01 prompt injection, LLM02, LLM05, LLM07, LLM10.
- Tối thiểu hóa dữ liệu, xin đồng ý, cho xóa tài khoản. Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15 (hiệu lực 01/01/2026), Nghị định 356/2025/NĐ-CP. Dữ liệu người dùng thật chỉ gửi khi dùng gói trả phí của Gemini. Khi so sánh 3 mô hình chỉ gửi dữ liệu thử nghiệm.

## Đánh giá (chương 4)

### Bộ dữ liệu
- 15 tình huống. 600–800 câu trả lời có gán nhãn: thu thật qua Google Form + dữ liệu AI tạo đã duyệt + câu bị làm sai theo luật. JFLEG làm tập kiểm tra bổ sung riêng.
- Hướng dẫn gán nhãn; người gán nhãn thứ 2 chấm ~100 câu → Cohen's kappa.
- Chia dev (~20%) / test (~80%).
- Đã có file mẫu `Response_evaluation_samples_300.xlsx` (300 câu, 6 tình huống).
- Giọng nói: ~100 câu tự ghi âm có cài lỗi + L2-ARCTIC (4 người nói giọng Việt, CC BY-NC 4.0) → đo WER và tỉ lệ giữ nguyên lỗi (Whisper có "sửa hộ" lỗi ngữ pháp không).

### Phương pháp cơ sở (baseline) và độ đo
- Ngữ pháp: LanguageTool (chạy local, dựa trên luật).
- Mức độ phù hợp: Sentence Transformers + ngưỡng.
- Từ vựng: so khớp chính xác vs spaCy (lemma).
- Công bằng: 3 cấu hình (LanguageTool / LLM không ngữ cảnh / LLM có ngữ cảnh); báo cáo riêng lỗi phụ thuộc ngữ cảnh.
- Độ đo: Precision, Recall, F1, F0.5, Accuracy, Macro-F1, Cohen's kappa, QWK; độ trễ p50/p95; độ ổn định (chạy lặp 5 lần); tỉ lệ JSON lỗi; chi phí cho 1.000 lượt nói. Tùy chọn: McNemar/bootstrap.
- So sánh 3 mô hình: cùng prompt, schema, few-shot, temperature, bộ test; chỉnh prompt trên tập dev với công sức như nhau (hoặc dùng nguyên prompt và ghi rõ); khóa phiên bản mô hình, ghi ngày chạy. Nhập vai chỉ so định tính trên vài chục hội thoại.
- Người dùng: SUS với 10–15 người + mức độ ưa thích 2 chế độ phản hồi.

## Sản phẩm liên quan (đã kiểm chứng từ nguồn chính thức)

| | ELSA – AI Roleplays | Duolingo Max – Roleplay / Video Call |
|---|---|---|
| Hội thoại | chủ đề có sẵn / tự tạo / ngẫu nhiên; A2–C | tình huống do chuyên gia soạn; video call với Lily (nhớ cuộc gọi trước) |
| Thời điểm phản hồi | sau khi kết thúc ("View Full Assessment") | sau khi kết thúc; video call có bản ghi |
| Nội dung chấm | nhận xét chung, phát âm, từ vựng, ngữ pháp + mẹo | độ chính xác, độ phức tạp + mẹo |
| Khác | gợi ý câu trả lời, dịch, nút báo lỗi | Explain My Answer, báo phản hồi không chính xác |

- Duolingo tự nhận "technology is never perfect", có chuyên gia rà nội dung AI.
- Nghiên cứu Võ Thị Minh Ngân (Tạp chí Công Thương, 02/2026, ĐH Công nghiệp TP.HCM): AI đôi khi đánh giá sai câu tiếng Anh giọng Việt dù dễ hiểu.
- Chưa xác nhận Duolingo Max có roleplay/video call cho khóa tiếng Anh dành cho người Việt.
- Định vị: không nhằm tốt hơn ELSA; là hệ thống nhỏ hơn nhưng được đo lường và minh bạch. Điểm khác biệt có cơ sở: tùy chọn phản hồi từng lượt; tiêu chí mức độ phù hợp với ngữ cảnh; đo và công bố độ chính xác của chính hệ thống; kiểm tra riêng với giọng Việt; cá nhân hóa có hiện lý do.

## Kế hoạch (trong đề cương)

| STT | Thời gian | Nội dung |
|---|---|---|
| 1 | 01/12–20/12/2026 | Tìm hiểu LLM, prompting, Whisper, Python/FastAPI; khảo sát ELSA, Duolingo |
| 2 | 21/12/2026–03/01/2027 | BPMN, phân tích yêu cầu, kiến trúc, use case, CSDL, JSON Schema |
| 3 | 04/01–17/01 | 15 tình huống, prompt v1, hướng dẫn gán nhãn |
| 4 | 18/01–04/02 | Backend FastAPI, Whisper, Gemini qua lớp trung gian, timeout/retry |
| 5 | 05/02–28/02 | App di động MVP (2 chế độ phản hồi, tổng kết), triển khai thử Docker |
| 6 | 01/03–14/03 | Thu thập + gán nhãn dữ liệu (bắt đầu song song từ tháng 2), kappa |
| 7 | 15/03–28/03 | Hồ sơ lỗi, gợi ý; tích hợp GPT, Claude, cơ chế dự phòng |
| 8 | 29/03–11/04 | Web quản trị |
| 9 | 12/04–18/04 | Rà soát bảo mật, hoàn thiện triển khai |
| 10 | 19/04–28/04 | Thực nghiệm: baseline, zero/few-shot, 3 mô hình, WER, độ trễ, độ ổn định, chi phí |
| 11 | 29/04–04/05 | Người dùng thử 2 chế độ, SUS, sửa lỗi |
| 12 | 05/05–09/05 | Hoàn thiện báo cáo, slide, demo |

## Việc còn mở trong đề cương `Ha_Anh_Quan_15.docx` (13/11/2026)
- Bản này thiếu mục Docker: 1.2.5 "Công cụ đóng gói và triển khai: Docker, Docker Compose" và 4.1 "Đóng gói và triển khai hệ thống bằng Docker" (4.1.1 kiến trúc triển khai, 4.1.2 đóng gói bằng Docker và Docker Compose, 4.1.3 triển khai lên máy chủ và cấu hình bảo mật).
- Mục 3.3 đang là "Tích hợp mô hình LLM" trong khi các phần khác vẫn ghi so sánh 3 mô hình + cơ chế dự phòng → nên đổi thành "Tích hợp các mô hình LLM và cơ chế dự phòng", hoặc bỏ đồng bộ toàn bộ.
- Đã bỏ câu "không huấn luyện hay tinh chỉnh mô hình" và dòng "Mã số: 748.02.01" ở bìa → cần chốt giữ hay bỏ.
- Còn sót "Roleplay" viết hoa trong "Duolingo Max (Roleplay, video call)".
- Ô chữ ký vẫn ghi "CÁN BỘ HƯỚNG DẪN" trong khi bìa ghi "Giảng viên hướng dẫn".

## Tài liệu tham khảo chính
1. Fang et al. (2023). Is ChatGPT a Highly Fluent Grammatical Error Correction System? arXiv:2304.01746 — LLM sửa thừa (over-correction).
2. Song et al. (2024). GEE! Grammar Error Explanation with LLMs. arXiv:2311.09517.
3. Zheng et al. (2023). Judging LLM-as-a-Judge with MT-Bench and Chatbot Arena. NeurIPS; arXiv:2306.05685.
4. Radford et al. (2023). Robust Speech Recognition via Large-Scale Weak Supervision (Whisper). arXiv:2212.04356.
5. Knill et al. (2024). Speak & Improve Corpus 2025. arXiv:2412.11986 (Challenge: arXiv:2412.11985).
6. Bannò, Knill, Gales (2024). Grammatical Error Feedback: An Implicit Evaluation Approach. arXiv:2408.09565 (tác giả cần đối chiếu lại).
7. Napoles et al. (2017). JFLEG. EACL. (HF: jhu-clsp/jfleg)
8. Zhao et al. (2018). L2-ARCTIC. Interspeech.
9. Northcutt et al. (2021). Pervasive Label Errors in Test Sets. arXiv:2103.14749.
10. McGuire (2025). ASR với tiếng Anh không bản ngữ. arXiv:2503.06924 (cần đối chiếu tên bài).
11. Brooke (1996). SUS.
12. OWASP Top 10 for LLM Applications 2025.
13. Tài liệu Gemini API, OpenAI API, Claude API; OMG BPMN 2.0.2 (2014).
14. Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15.
15. Võ Thị Minh Ngân (2026). Integrating AI in EFL speaking instruction. Tạp chí Công Thương.
16. PLOS ONE (2025). English major students' satisfaction with ELSA Speak (205 sinh viên Việt Nam). doi:10.1371/journal.pone.0317378.

## Các file đã tạo bên chat
- `De_cuong_so_bo_va_cau_hoi_trao_doi.docx` — đề cương sơ bộ + 18 câu hỏi cho cô (timeline cũ).
- `Prompt_tao_app_demo.docx` — prompt tạo demo trên Google AI Studio.
- `Ra_soat_de_tai_va_kha_thi.docx` — rà soát yêu cầu, khả thi 3 mức, rủi ro.
- `Response_evaluation_samples_300.xlsx` — 300 câu mẫu có nhãn.
- `De_cuong_chi_tiet_Ha_Anh_Quan.docx` — đề cương theo mẫu (bạn đã sửa thành `Ha_Anh_Quan_15.docx`).
