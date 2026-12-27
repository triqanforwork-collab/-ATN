# PB-25: đăng ký, đăng nhập, quên mật khẩu

Sinh viên duyệt phạm vi ngày 27/12/2026, cùng ngày duyệt thêm màn hỏi tên khi lần đầu vào bằng Google và ô xác nhận độ tuổi. Yêu cầu: SRS mục 3.1 (FR-AUTH-01..13), FR-ACC-01, NFR-04, mục 6.3.

## Mục tiêu

Tài khoản thật thay cho người học thử `DEV_USER_EMAIL`, và 5 màn xác thực của ứng dụng gọi máy chủ thật.

Không làm: gửi SMS thật (trước sprint 11), Google trên iOS và web, lưu kết quả khảo sát (PB-29), xóa tài khoản (PB-48), giới hạn tần suất theo địa chỉ mạng (đợt rà soát bảo mật, sprint 9).

## Cách làm đã chọn

| Điểm | Chọn | Vì sao không chọn cách khác |
|---|---|---|
| Phiên đăng nhập | Một JWT 30 ngày, có `token_version` | Thêm refresh token thì phải thêm bảng; `token_version` đã thu hồi được ngay |
| Mã đặt lại mật khẩu | JWT 10 phút, `aud` khác JWT đăng nhập | Lưu CSDL thì thêm cột; đổi mật khẩu tăng `token_version` nên mã chỉ dùng được một lần |
| Mã OTP | 6 số ngẫu nhiên, lưu HMAC với khóa máy chủ | Băm thường thì ai đọc được CSDL thử 1 triệu mã là ra |
| Google | Máy chủ kiểm tra chữ ký ID token bằng khóa công khai của Google | Firebase thêm một dịch vụ giữ dữ liệu người học |
| Email Google trùng tài khoản mật khẩu | Báo 409, hướng dẫn dùng mật khẩu hoặc Quên mật khẩu | Tự gộp thì người đăng ký trước bằng email của người khác vào được tài khoản sau khi gộp |
| Lần đầu vào bằng Google | Hỏi tên hiển thị và xác nhận độ tuổi, bấm Tiếp tục mới tạo tài khoản | Tạo tài khoản ngay rồi mới hỏi thì người đổi ý vẫn để lại dữ liệu trong CSDL |
| Độ tuổi | Ô tự xác nhận từ đủ 16 tuổi hoặc cha mẹ, người giám hộ đã đồng ý, ở cả ba cách đăng ký | Hỏi ngày sinh thì phải giữ một dữ liệu cá nhân không dùng vào việc gì, mà người học vẫn khai sai được |

## Quy tắc

- Định danh gửi lên là một chuỗi `identifier`: email (đổi về chữ thường) hoặc `+84…` không có số 0 đầu.
- Sai mật khẩu 5 lần liên tiếp thì khóa đăng nhập 15 phút. Lượt thử được ghi vào CSDL trước khi so mật khẩu, nên gửi nhiều lời gọi cùng lúc cũng không vượt được 5 lần. Đặt lại mật khẩu thì mở khóa.
- Sai mật khẩu, tài khoản không có, đang bị khóa: cùng mã 401, cùng thông báo, cùng thời gian xử lý.
- Câu báo đăng nhập không thành công luôn kèm gợi ý bấm Tiếp tục với Google, dù nguyên nhân là gì, nên không lộ tài khoản nào tạo bằng Google.
- `POST /auth/google` gặp người chưa có tài khoản thì chỉ trả `suggested_name`, chưa lưu gì. Ứng dụng giữ ID token trong bộ nhớ, gửi lại kèm tên và xác nhận độ tuổi tới `POST /auth/google/register`; token đã hết hạn thì báo lỗi và quay lại màn trước để bấm Google lần nữa.
- Tài khoản bị khóa mà vào bằng Google thì báo thẳng lý do (403 `account_locked`), vì Google đã xác nhận đúng chủ tài khoản.
- Tài khoản tạo bằng Google chưa có mật khẩu; đặt qua Quên mật khẩu thì sau đó dùng được cả hai cách.
- `users.age_confirmed_at` là thời điểm tự xác nhận độ tuổi, bắt buộc có. Đây là lời tự khai, máy chủ không kiểm chứng.
- OTP hạn 180 giây, sai 5 lần thì hủy, dùng xong thì hủy. Hai lần gửi cách nhau ít nhất 60 giây; gửi sớm hơn thì máy chủ trả lời như thường nhưng giữ mã cũ (báo khác đi là lộ email nào có tài khoản), còn ứng dụng khóa nút Gửi lại trong 60 giây đó.
- Chưa cấu hình được kênh gửi thì báo 503 cho mọi định danh, không giả vờ đã gửi.
- Mật khẩu 6–128 ký tự, băm argon2id (19 MiB, 2 vòng, theo khuyến nghị của OWASP).
- Ứng dụng giữ phiên trong secure storage. Mở ứng dụng thì hỏi `GET /me`: 401 thì xóa phiên, về màn đăng nhập; mất mạng thì vẫn vào màn chào mừng bằng thông tin đã lưu.
- Đăng xuất khi mất mạng vẫn xóa phiên trên máy.

## Biến môi trường mới

`JWT_SECRET` (thiếu thì máy chủ tạo tạm, khởi động lại là mọi người phải đăng nhập lại), `SMTP_USER`, `SMTP_PASSWORD`, `GOOGLE_CLIENT_ID` trong `.env`; `SMS_TO_LOG`, `WEB_ORIGINS` trong `compose.yaml`, chỉ cho máy dev.

## Thứ tự làm

1. Máy chủ: `app/auth.py` (JWT, `current_user`), `app/account.py` (API), kiểm tra bằng `tests/test_account.py`.
2. Ứng dụng: đổi tên gói thành `com.weesay.app`, `lib/data/auth_api.dart`, nối 5 màn.
3. Chạy thật trên máy ảo Android.
