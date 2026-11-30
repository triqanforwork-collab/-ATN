# Prototype: ứng dụng luyện hội thoại tiếng Anh với AI

## 1. Mục tiêu

Ứng dụng di động giúp người Việt (trình độ A2–B2) luyện nói tiếng Anh: người học chọn một tình huống (nhà hàng, khách sạn, phỏng vấn…), nói chuyện bằng giọng với AI đóng vai (bồi bàn, lễ tân, người phỏng vấn). Mỗi câu người học nói được chấm theo 4 tiêu chí và góp ý bằng tiếng Việt.

**Đây là prototype giao diện.** Mục tiêu là bấm thử được toàn bộ luồng người dùng trên điện thoại. **Không có backend, không gọi AI thật, không ghi âm thật.** Toàn bộ dữ liệu đọc từ các file JSON giả trong thư mục `spec/`.

## 2. Công nghệ

- Flutter (Dart), Material 3, chạy trên Android (iOS nếu có máy).
- Tạo project Flutter trong thư mục `app/`. Copy `scenarios.json`, `mock_session.json`, `mock_user.json` vào `app/assets/mock/`.
- Quản lý state: `setState`, chỉ dùng `provider` nếu thật sự cần chia sẻ state giữa nhiều màn hình.
- Đọc giọng AI: `flutter_tts` (giọng en-US). Nếu cài lỗi thì bỏ qua, không bắt buộc.
- Mọi việc đọc dữ liệu đi qua **một class duy nhất** `MockRepository` (file `lib/data/mock_repository.dart`). Giai đoạn sau sẽ thay class này bằng code gọi API thật, các màn hình không phải sửa.
- Không thêm package nào khác nếu không thật sự cần.

## 3. Màn hình và luồng

```
Khảo sát đầu vào (lần đầu mở app)
        ↓
Trang chủ ──→ Chi tiết tình huống ──→ Hội thoại ──→ Tổng kết ──→ về Trang chủ
```

### 3.1 Khảo sát đầu vào
Hiện ở lần đầu mở app. Mỗi câu một trang, có thanh tiến độ:
1. Trình độ tự đánh giá: A2 / B1 / B2 (kèm mô tả ngắn mỗi mức).
2. Mục tiêu: du lịch / phỏng vấn xin việc / công việc hằng ngày.
3. Lĩnh vực (ô nhập tự do, có thể bỏ qua).
4. Thời gian luyện mỗi ngày: 5 / 10 / 15 / 30 phút.
5. Điểm yếu tự nhận (chọn nhiều): thì động từ, mạo từ, giới từ, chia động từ theo chủ ngữ, trật tự từ, từ vựng, nói chậm/ngập ngừng.

Lưu tạm trong bộ nhớ là đủ (chưa cần lưu xuống máy).

### 3.2 Trang chủ
- Lời chào + mục tiêu đã chọn.
- **Gợi ý hôm nay:** 1–2 thẻ tình huống lấy từ `mock_user.json > recommendations`, mỗi thẻ hiện **lý do gợi ý** (ví dụ: "Bạn hay sai thì quá khứ, tình huống này luyện nhiều câu kể lại sự việc"). Đây là tính năng quan trọng.
- Danh sách tất cả tình huống từ `scenarios.json`: tên, trình độ, số từ vựng mục tiêu.
- Khối nhỏ "Lỗi bạn hay gặp": 3 loại lỗi đầu trong `mock_user.json > error_profile`.

### 3.3 Chi tiết tình huống
- Tên, mô tả, vai của AI và vai của người học.
- Mục tiêu hội thoại, danh sách **các mốc** cần đạt, danh sách **từ vựng mục tiêu**.
- Chọn chế độ (2 lựa chọn, có mô tả):
  - **chế độ luyện tập:** sau mỗi câu hiện chấm xanh/vàng, bấm vào để xem góp ý;
  - **chế độ mô phỏng thực tế:** không hiện góp ý trong lúc nói, chỉ xem ở cuối.
- Nút "Bắt đầu".

### 3.4 Hội thoại (màn hình chính, làm kỹ nhất)
- Dạng chat: bong bóng AI bên trái, bong bóng người học bên phải.
- Mở đầu: AI nói `opening_line` của tình huống (hiện chữ + đọc TTS).
- Nút micro lớn ở dưới, **giữ để nói**. Prototype giả lập: khi nhả nút thì hiện trạng thái "Đang xử lý…" khoảng 1,5 giây, rồi chèn câu người học tiếp theo trong `mock_session.json > turns[i].user_text`, sau đó hiện `ai_reply`.
- **Chế độ luyện tập:** cạnh bong bóng người học có chấm màu theo `analysis.status` (`green` / `yellow`). Bấm vào chấm sẽ mở bottom sheet hiện góp ý (xem mục 3.5).
- **Chế độ mô phỏng thực tế:** không hiện chấm, không hiện góp ý.
- Thanh nhỏ phía trên hiện số mốc đã đạt / tổng số mốc (cả 2 chế độ).
- Nút "Kết thúc" (luôn bấm được). Hết lượt trong file mock thì tự gợi ý kết thúc.
- Có nút hiện/ẩn bản dịch hoặc gợi ý câu trả lời: **không làm** ở prototype.

### 3.5 Bottom sheet góp ý một lượt
Hiện theo thứ tự:
1. **Điểm làm tốt** (`positive_note_vi`), luôn hiện đầu tiên, giọng khích lệ.
2. **Ngữ pháp:** mỗi lỗi hiện đoạn sai (gạch đỏ) → đoạn sửa (xanh), loại lỗi bằng tiếng Việt, giải thích ngắn. Tối đa 3 lỗi. Không có lỗi thì ghi "Không có lỗi ngữ pháp".
3. **Mức độ phù hợp:** nhãn (phù hợp / phù hợp một phần / lạc đề) + giải thích.
4. **Từ vựng mục tiêu:** từ đã dùng (chip xanh), từ chưa dùng (chip xám).
5. **Độ trôi chảy:** tốc độ nói (từ/phút), số lần ngừng dài.

Bảng tên tiếng Việt của loại lỗi:

| type | Hiển thị |
|---|---|
| tense | Thì động từ |
| article | Mạo từ |
| sva | Chia động từ theo chủ ngữ |
| preposition | Giới từ |
| word_order | Trật tự từ |
| word_form | Dạng từ |
| plural | Số nhiều |
| other | Khác |

### 3.6 Tổng kết (cả 2 chế độ)
Lấy từ `mock_session.json > summary`:
- Điểm trung bình 4 tiêu chí (thang 0–100), hiện dạng thanh hoặc vòng tròn.
- 3 lỗi lặp lại nhiều nhất.
- Các mốc đã hoàn thành (tích xanh) và chưa hoàn thành.
- Các câu nên nói lại: câu gốc → câu gợi ý.
- Nút "Luyện lại" và "Về trang chủ".
- Ở chế độ mô phỏng thực tế, cho xem lại từng lượt kèm góp ý ở cuối trang tổng kết.

## 4. Yêu cầu chung

- Giao diện tiếng Việt. Nội dung hội thoại tiếng Anh.
- Chỉ viết hoa chữ đầu câu và tên riêng ("chế độ luyện tập", không viết "Chế Độ Luyện Tập").
- Giọng văn góp ý khích lệ, không chê.
- Bố cục gọn, chữ đủ lớn, bấm được bằng một tay. Có trạng thái loading và trạng thái rỗng.

## 5. Ngoài phạm vi prototype (không làm)

- Backend, API, đăng nhập/đăng ký, cơ sở dữ liệu.
- Gọi AI thật (Gemini, Whisper…), ghi âm thật.
- Web quản trị.
- Luật gợi ý thật (prototype chỉ hiện gợi ý có sẵn trong mock).
- Đa ngôn ngữ, dark mode, thông báo đẩy.

## 6. Mô tả dữ liệu mock

- `scenarios.json`: danh sách tình huống. `milestones` là các mốc hội thoại, `target_vocab` là từ vựng mục tiêu, `common_error_types` là loại lỗi tình huống này hay làm người học mắc.
- `mock_session.json`: một phiên hội thoại mẫu của tình huống `restaurant_order`, gồm từng lượt (`turns`) kèm kết quả chấm (`analysis`) và phần tổng kết (`summary`). Dùng cùng một phiên này cho mọi tình huống ở prototype.
- `mock_user.json`: kết quả khảo sát, hồ sơ lỗi, gợi ý kèm lý do, lịch sử phiên.

`analysis.fluency` trong hệ thống thật được tính từ mốc thời gian của từng từ trong bản nhận dạng giọng nói, không do AI chấm. Ở prototype đây là số giả.
