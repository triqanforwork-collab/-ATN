# Kế hoạch dữ liệu WeeSay (PB-36, PB-37)

Cập nhật 14/12/2026. Áp dụng cho chương 4 và phần nội dung app.

WeeSay không huấn luyện mô hình. LLM được gọi qua API kèm prompt, nên dữ liệu chỉ dùng cho hai việc: **đánh giá** độ tin cậy của phần chấm, và làm **nội dung** cho app (tình huống, lộ trình ôn tập).

## 1. Bộ đánh giá câu trả lời (600–800 câu có nhãn)

### 1.1 Nguồn và số lượng mục tiêu

| Nguồn (cột "Nguồn") | Số câu | Cách làm | Rủi ro, cách xử lý |
|---|---|---|---|
| `thật` | 200–250 | Google Form (PB-23): cho xem tình huống và câu AI hỏi, người học gõ câu trả lời như khi nói. Ẩn danh, có xin đồng ý | Thu chậm: mở form từ tháng 2, gửi qua lớp, CLB tiếng Anh |
| `AI sinh` | 250–300 | Đã có 300 câu nháp trong `Response_evaluation_samples_300.xlsx`. Sinh thêm cho 9 tình huống còn lại | Bản nháp do Claude soạn, mà Claude Haiku là 1 trong 3 mô hình đem so. Phần mới sinh thêm nên dùng một mô hình mã nguồn mở (ví dụ dòng Llama qua Groq). Báo cáo kết quả **tách theo nguồn** |
| `luật` | 150–200 | Script `experiments/pb36_error_injection/inject_errors.py`: lấy câu đúng rồi cài 1 lỗi theo loại | Câu có thể sai nhưng vẫn tự nhiên hoặc vẫn đúng: người duyệt bỏ câu không ổn. Dùng để bù các loại lỗi đang thiếu |

Tổng khoảng 700 câu, trải đều 15 tình huống (khoảng 45 câu mỗi tình huống).

### 1.2 Cân bằng nhãn

- Khoảng 35–40% câu **không có lỗi**, để đo việc chấm nhầm câu đúng (false positive). Luật góp ý "không bắt lỗi câu đúng nhưng chưa hay" cần được kiểm chứng trên phần này.
- Mỗi loại lỗi có ít nhất 30 câu. Bản nháp hiện thiếu `word_order` (5) và `preposition` (8), nên bù bằng script.
- Mức độ phù hợp: khoảng 80% `relevant`, 10% `partially_relevant`, 10% `off_topic`.
- Đánh dấu cột "cần ngữ cảnh?" để báo cáo riêng các lỗi chỉ phát hiện được khi biết câu AI hỏi.

### 1.3 Quy trình

1. Chốt 15 tình huống (PB-20), vì câu đánh giá phải gắn với tình huống.
2. Viết hướng dẫn gán nhãn (PB-22), dựa trên luật trong tab "Huong dan" của file nháp.
3. Thu và sinh dữ liệu theo bảng 1.1, dồn vào một file có cấu trúc cột như tab "Du lieu".
4. Sinh viên duyệt từng câu: cột "Trạng thái duyệt", đếm số nhãn đã sửa để ghi vào báo cáo.
5. Người thứ 2 gán độc lập khoảng 100 câu lấy ngẫu nhiên, rồi tính Cohen's kappa (PB-37).
6. Chia tập: **dev 20% / test 80%**, phân tầng theo tình huống và nguồn. Chỉ chỉnh prompt trên dev; few-shot lấy 2–3 câu từ dev; không đưa tập test vào prompt.
7. Khóa tập test (ghi ngày, số câu, mã hash file) trước khi chạy thực nghiệm chương 4.

## 2. Bộ dữ liệu công khai dùng thêm

Đồ án không thương mại nên các license phi thương mại dùng được. Kiểm tra lại license khi tải và trích dẫn đúng bài báo gốc.

| Bộ dữ liệu | Dùng cho | Quy mô | Cách lấy, license |
|---|---|---|---|
| JFLEG | Tập kiểm tra ngữ pháp bổ sung (đã có trong đề cương) | Khoảng 1.500 câu viết của người học, 4 bản sửa mỗi câu | github.com/keisks/jfleg, CC BY-NC-SA 4.0 |
| W&I+LOCNESS (BEA-2019) | Tham khảo cách phân loại lỗi, lấy thêm câu lỗi thật theo loại | Bài viết người học, nhãn lỗi theo loại | Đăng ký tại trang BEA-2019 shared task, chỉ dùng cho nghiên cứu |
| L2-ARCTIC | Đo WER và tỉ lệ giữ nguyên lỗi của Whisper với giọng Việt | 24 người nói, trong đó 4 người tiếng mẹ đẻ là tiếng Việt | Đăng ký tải tại trang L2-ARCTIC (Texas A&M), CC BY-NC 4.0 |
| DailyDialog | Ngữ cảnh hội thoại đời thường khi sinh câu cho tiêu chí mức độ phù hợp | Khoảng 13.000 đoạn hội thoại | CC BY-NC-SA 4.0 |

Giọng nói tự ghi: khoảng 100 câu cài lỗi sẵn, lấy từ tập test, mỗi câu ghi âm một lần. File để trong `experiments/` (không commit nếu có giọng người khác chưa đồng ý).

## 3. Nội dung app

| Nội dung | Nguồn tham khảo | Ghi chú |
|---|---|---|
| 15 tình huống | Tự soạn. Có thể tham khảo chủ đề thi nói phổ biến, không chép nguyên văn | Soạn trên web quản trị (UR-20); bản đầu trong PB-20 |
| Từ vựng theo trình độ A1–B2 | CEFR-J Wordlist (miễn phí cho nghiên cứu, ghi nguồn) | Không chép nguyên Oxford 3000/5000 hay English Vocabulary Profile vì có bản quyền; chỉ dùng để đối chiếu cấp độ |
| Ngữ pháp A1–C2 | British Council/EAQUALS Core Inventory for General English (PDF miễn phí) | Ví dụ tự viết |
| IPA | 44 âm chuẩn | Không vướng bản quyền |

Nội dung lộ trình soạn trên Google Sheet "Nội dung lộ trình ôn tập WeeSay" (PB-68), cột ghi nguồn cho mỗi mục.

## 4. Việc tiếp theo

- [x] PB-20: chốt 15 tình huống (`Docs/Tinh_huong_15.md`); đổi mã tình huống trong file nháp theo bảng ở đó
- [ ] PB-22: hướng dẫn gán nhãn chính thức
- [ ] PB-23: Google Form thu câu trả lời (hỏi cô trước)
- [ ] Chạy script cài lỗi trên các câu đúng của file nháp, duyệt kết quả
- [ ] Đăng ký tải L2-ARCTIC và W&I+LOCNESS (cần thời gian chờ duyệt)
