# PB-42..PB-45, PB-47: web quản trị chạy với máy chủ thật

Bản đề xuất ngày 27/12/2026, chờ sinh viên duyệt. Yêu cầu: SRS mục 3.10 (FR-ADM-01..24, 29..32), UC-A01..06, UC-A08, NFR-07, mục 6.3. Kế hoạch thực hiện: `Docs/superpowers/plans/2026-12-27-web-quan-tri.md`.

## Mục tiêu

Web quản trị hiện là bản mẫu: nhập mật khẩu bất kỳ cũng vào được, mọi con số là giả. Đợt này thay bằng đăng nhập thật và dữ liệu thật cho 6 trang: Tình huống, Người dùng, Tổng quan, Phiên luyện, Theo dõi AI, Prompt.

Không làm:

- **PB-46 (cấu hình mô hình):** làm cùng PB-41, vì chưa có GPT và Claude thì đổi mô hình chưa có tác dụng. Mục "Cấu hình mô hình" ẩn khỏi menu cho tới lúc đó.
- Triển khai lên máy chủ (`admin-web`, HTTPS): PB-35.
- Tạo quản trị viên từ giao diện: SRS không yêu cầu. Quản trị viên đầu tiên tạo bằng một câu SQL ghi trong `backend/README.md`.
- Quản lý nội dung ôn tập (FR-LRN-09 nói rõ V1 không có).

## Điều sinh viên đã chốt ngày 27/12/2026

| Điểm | Chốt | Áp dụng |
|---|---|---|
| Phiên quản trị hết hạn (FR-ADM-02) | 30 phút không thao tác | Đợt này |
| Số dòng mỗi trang (FR-ADM-09) | 20 | Đợt này |
| Ngưỡng cảnh báo lỗi AI (FR-ADM-23) | 1% | Đợt này |
| Temperature (FR-ADM-26) | Bỏ khỏi web quản trị, ba mô hình chạy mức mặc định | Sửa SRS đợt này, mã ở PB-41 và PB-46 |
| Mô hình chính bị treo (NFR-02) | Quá 12 giây thì chuyển ngay sang dự phòng; lỗi trả về nhanh vẫn thử lại 2 lần; thời gian chờ chỉnh được từ 5 đến 15 giây | Sửa SRS đợt này, mã ở PB-41 và PB-46 |

Lý do bỏ temperature: tài liệu của Google và Anthropic đều khuyên không gửi tham số này cho Gemini 3.x ([nguồn](https://ai.google.dev/gemini-api/docs/latest-model.md.txt)) và Claude Haiku 5.5 ([nguồn](https://platform.claude.com/docs/en/models/haiku-5-5/migration-guide)).

## Cách làm

| Cách | Được | Mất |
|---|---|---|
| **Làm trọn từng PB: API, trang web, kiểm tra (đề xuất)** | Xong PB nào sinh viên bấm thử và duyệt được PB đó | Tệp dùng chung bị sửa nhiều lần |
| Làm hết API rồi mới nối giao diện | Viết backend liền mạch | Tới cuối mới bấm thử được; dạng dữ liệu sai thì sửa cả hai bên |

| Điểm | Chọn | Vì sao không chọn cách khác |
|---|---|---|
| Phiên quản trị | JWT loại `admin`, hạn tối đa 12 giờ. Mỗi lời gọi của web quản trị cập nhật `last_active_at` (lời gọi từ ứng dụng người học bằng cùng tài khoản thì không); trang quản trị đang có người gõ phím, di chuột thì 5 phút gọi `GET /me` một lần; để quá 30 phút thì JWT hết dùng được | Cấp JWT mới ở mỗi lời gọi thì ứng dụng phải thay liên tục; thêm bảng phiên thì phải đổi CSDL |
| Token của ứng dụng người học | Không dùng được cho `/admin`, kể cả khi tài khoản là quản trị viên | Token ứng dụng sống 30 ngày, lộ một lần là mất quyền quản trị 30 ngày |
| Xóa tình huống | Luôn xóa mềm, kể cả khi chưa có phiên | Xóa hẳn 1 trong 15 tình huống nạp sẵn thì máy chủ khởi động lại sẽ tự thêm lại |
| Prompt có biến lạ | Từ chối lưu, nêu tên biến | Lưu rồi mới biết thì mọi lượt nói của phiên mới đều hỏng |
| Mã tình huống mới | Máy chủ sinh từ tên tiếng Anh (`Buying a SIM card` → `buying_a_sim_card`) | Mã theo thời gian thì đọc log và số liệu chương 4 không biết là tình huống nào |
| Trang chưa nối máy chủ | Ẩn khỏi menu | Để lẫn thì không phân biệt được số thật với số giả |

CSDL không phải sửa: 15 bảng hiện có đủ cột.

## Quy tắc

- **Đăng nhập:** sai mật khẩu, không phải quản trị viên, bị khóa, không có tài khoản đều nhận cùng câu "Email hoặc mật khẩu không đúng" và cùng thời gian xử lý. Sai 5 lần thì khóa 15 phút như người học.
- **Mã lỗi:** không có token hoặc hết hạn thì 401; token của người học thì 403.
- **Nhật ký:** mọi thao tác ghi thêm một dòng `admin_audit_log` trong cùng giao dịch, không chứa dữ liệu cá nhân của người học. Xóa tài khoản chỉ ghi mã tài khoản.
- **Phiên luyện được tính** là phiên có ít nhất một lượt nói, vì phiên không có lượt nào cũng không vào lịch sử của người học (FR-CONV-07).
- **"n ngày gần nhất"** là hôm nay và n − 1 ngày trước, tính theo giờ Việt Nam.
- **Người dùng** trong mọi con số là người học, không tính quản trị viên. "Đang hoạt động" là chưa bị khóa.
- **Khóa tài khoản** tăng `token_version` nên phiên đang mở trên điện thoại hết hiệu lực ngay.
- **Xóa tài khoản** xóa cả thư mục ghi âm. Xóa tệp hỏng thì hủy cả việc xóa trong CSDL và báo lỗi, để không còn bản ghi âm sót lại mà không ai biết. PB-48 dùng lại hàm này.
- **Độ trễ p50, p95** tính trên mọi lời gọi, kể cả lời gọi hỏng, vì người học chờ cả những lần đó.
- **Chi phí 1.000 lượt nói** = 1.000 × (tổng chi phí nhập vai ÷ số lời gọi nhập vai thành công + tổng chi phí phân tích ÷ số lời gọi phân tích thành công). Tiền của lần gọi hỏng nằm trong tổng. Mô hình thiếu một trong hai loại thì hiện "–".
- **Tỉ lệ lỗi** = (lỗi + hết thời gian) ÷ số lời gọi, từ 1% trở lên thì gắn nhãn cảnh báo (FR-ADM-23). JSON không hợp lệ đếm ở cột riêng.
- **CSV** chỉ có 8 cột số liệu ở FR-ADM-24, thời điểm ghi theo giờ Việt Nam kèm `+07:00`.
- **Prompt nhập vai** phải có đủ 6 biến `ai_role`, `user_role`, `level`, `description_vi`, `ai_facts`, `milestone_plan` và không có biến nào khác. **Prompt phân tích** không có biến, vì máy chủ gửi ngữ cảnh ở tin nhắn riêng.
- **Biểu mẫu tình huống** thêm ô "Thông tin AI được dùng" (`ai_facts`). Bản mẫu thiếu ô này, sửa một tình huống là mất phần thông tin giữ cho AI không bịa.

## Phụ thuộc

Đợt PB-29..PB-34 đang làm trên cùng các tệp (`main.py`, `conversation.py`, `api.dart`, `scenario.dart`). Đợt này bắt đầu sau khi PB-34 xong: không giẫm lên nhau, và web quản trị có phiên luyện thật kèm điểm để xem. Trước lúc đó số liệu chỉ có từ dữ liệu mẫu.
