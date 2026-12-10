# Rà soát giao diện WeeSay (prototype Flutter)

Ngày: 10/12/2026 · Người rà: Claude Code · Skill: `design:design-critique`, `design:accessibility-review` (WCAG 2.1 AA)
Phạm vi: bản web của `prototype/app` ở khung 375×812. Luồng đã chạy: chào mừng → trang chủ → chi tiết tình huống → đồng ý dữ liệu → quyền micro → 2 lượt luyện tập → góp ý → kết thúc → tổng kết → Lộ trình → Hồ sơ. Chưa thử: khảo sát 5 bước, đăng ký/quên mật khẩu, chế độ mô phỏng, trình đọc màn hình thật (TalkBack/VoiceOver).

## Ấn tượng chung

Giao diện sạch, nhất quán màu xanh lá – trắng, linh vật mèo tạo được thiện cảm. Luồng luyện nói rõ ràng: màn đồng ý dữ liệu và hộp thoại xin quyền micro giải thích lý do bằng lời dễ hiểu, bảng góp ý có "Điểm làm tốt" đặt trước lỗi, đúng luật góp ý khích lệ. Vấn đề lớn nhất là **màu xanh chủ đạo `#269B59` quá nhạt để làm nền hoặc màu chữ**: chưa đạt độ tương phản 4,5:1, mà màu này có mặt ở mọi nút chính, mọi liên kết và bong bóng câu của người học.

## Đo độ tương phản

| Thành phần | Chữ / nền | Tỉ lệ | Yêu cầu | Đạt? |
|---|---|---|---|---|
| Chữ nút chính, bong bóng người học (trắng trên xanh) | `#FFFFFF` / `#269B59` | 3,55 | 4,5 | ❌ |
| Liên kết, "Luyện ngay →", "Kết thúc", câu sửa trong tổng kết | `#269B59` / `#FFFFFF` | 3,55 | 4,5 | ❌ |
| "Vì sao gợi ý", "Điểm làm tốt" (xanh trên nền mint) | `#269B59` / `#EAF8ED` | 3,24 | 4,5 | ❌ |
| Chữ phụ `textMuted` trên trắng | `#5A7366` / `#FFFFFF` | 5,15 | 4,5 | ✅ |
| Chữ phụ trên nền mint | `#5A7366` / `#EAF8ED` | 4,69 | 4,5 | ✅ |
| Chữ đậm `darkGreen` trên mint | `#193B2B` / `#EAF8ED` | 11,25 | 4,5 | ✅ |
| Chữ lỗi đỏ trên trắng | `#D94B4B` / `#FFFFFF` | 4,15 | 4,5 | ❌ (sát ngưỡng) |
| Chấm vàng "có góp ý" | `#F2B43A` / `#FFFFFF` | 1,85 | 3 (thành phần đồ họa) | ❌ |
| Viền ô nhập, viền thẻ, radio chưa chọn | `#D5EBD9` / `#FFFFFF` | 1,26 | 3 | ❌ |
| Biểu tượng lửa chuỗi ngày (`deepOrange`) | `#FF5722` / `#FFFFFF` | 3,16 | 3 | ✅ |

## Khả năng tiếp cận (WCAG 2.1 AA)

| # | Vấn đề | Tiêu chí | Mức | Đề xuất |
|---|---|---|---|---|
| 1 | Màu xanh chủ đạo làm chữ trắng trên nút và làm màu liên kết chỉ đạt 3,55:1 | 1.4.3 | 🔴 Nghiêm trọng | Đổi `primaryGreen` sang tông đậm hơn, ví dụ `#1E7E47` (đã có sẵn trong linh vật, trắng trên nền này ≈ 5,1:1). Giữ `#269B59` cho mảng trang trí, thanh tiến độ |
| 2 | Chấm xanh/vàng chỉ phân biệt bằng màu, chấm vàng gần như không thấy trên nền trắng (1,85:1) | 1.4.1, 1.4.11 | 🔴 Nghiêm trọng | Thêm hình hoặc biểu tượng khác nhau (✓ cho ổn, ! cho có góp ý), đổi vàng sang tông đậm (ví dụ `#B7791F`, 3,64:1). Chấm này là tín hiệu cốt lõi của chế độ luyện tập |
| 3 | Nút micro là `GestureDetector` trần, không có nhãn hay vai trò nút: trình đọc màn hình không đọc và không bấm được | 4.1.2 | 🔴 Nghiêm trọng | Bọc `Semantics(button: true, label: 'Giữ để nói')`. Hai chấm màu và bong bóng bấm được cũng cần nhãn ("Câu có góp ý, chạm để xem") |
| 4 | Thao tác "nhấn giữ để nói" không có cách khác cho người khó giữ lâu | 2.5.1 | 🟡 Vừa | Thêm tùy chọn "chạm để bắt đầu, chạm lần nữa để gửi" trong Cài đặt |
| 5 | Viền ô nhập, viền thẻ và radio chưa chọn gần như vô hình (1,26:1) | 1.4.11 | 🟡 Vừa | Dùng màu viền đậm hơn cho thành phần tương tác (ví dụ `#789C86`, 3,04:1); giữ `border` nhạt cho thẻ trang trí |
| 6 | Chữ đỏ báo lỗi đạt 4,15:1 | 1.4.3 | 🟡 Vừa | Đậm lên một chút, ví dụ `#C13A3A` (5,34:1) |
| 7 | Có 13 chỗ cỡ chữ 12 (chú thích chế độ, nhãn phụ). Bản web chưa thử phóng to chữ 200% | 1.4.4 | 🟢 Nhẹ | Nâng tối thiểu lên 13–14; thử `textScaler` 2.0 xem có tràn chữ không |
| 8 | Chấm màu 14×14, các thẻ nhãn (chip) cao khoảng 30 | 2.5.5 | 🟢 Nhẹ | Vùng chạm tối thiểu 44×44 (bong bóng đã bấm được nên chấm chỉ cần nới vùng chạm) |

## Tính dễ dùng

| Phát hiện | Mức | Đề xuất |
|---|---|---|
| Tổng kết ghi "3 lỗi lặp lại nhiều nhất" nhưng phiên chỉ có 2 loại lỗi (chữ cố định ở `summary_screen.dart:83`) | 🟡 Vừa | Đổi thành "Lỗi lặp lại nhiều nhất" hoặc ghi đúng số |
| Nút "Bắt đầu" ở chi tiết tình huống nằm dưới cùng, phải cuộn mới thấy | 🟡 Vừa | Ghim nút ở đáy màn (bottom bar) |
| "Câu nên nói lại" chỉ để đọc, chưa có cách luyện lại đúng câu đó | 🟡 Vừa | Thêm nút nghe mẫu (TTS) và nút "Nói lại câu này" |
| Bốn thanh điểm cùng một màu xanh dù 62 hay 80: người học không thấy ngay tiêu chí nào yếu | 🟢 Nhẹ | Làm nổi tiêu chí thấp nhất (màu khác hoặc nhãn "cần luyện") |
| Thẻ trạng thái "Đã học" ở Lộ trình là viên thuốc nền xanh đậm, trông giống nút bấm | 🟢 Nhẹ | Dùng nền mint + chữ đậm, hoặc chỉ dùng biểu tượng ✓ |
| Thanh tiến độ trống (mint trên trắng) gần như không thấy | 🟢 Nhẹ | Đậm màu nền thanh lên một bậc |
| Lời AI trong hội thoại chưa có nút nghe lại | 🟢 Nhẹ | Thêm biểu tượng loa cạnh bong bóng AI |

## Phân cấp thị giác

- **Mắt nhìn vào đâu đầu tiên:** trang chủ là lời chào và thẻ gợi ý đầu, đúng mục tiêu. Hai thẻ gợi ý nặng ngang nhau nên chưa rõ đâu là gợi ý chính. Có thể làm thẻ đầu nổi hơn.
- **Hướng đọc:** trên xuống, rõ ràng. Bảng góp ý đi theo thứ tự điểm tốt → ngữ pháp → phù hợp → từ vựng, hợp lý.
- **Nhấn mạnh:** chữ sửa lỗi (xanh, đậm) và chữ sai (đỏ, gạch ngang) phân biệt bằng cả màu lẫn kiểu chữ, tốt.

## Nhất quán

| Thành phần | Vấn đề | Đề xuất |
|---|---|---|
| Biểu tượng chuỗi ngày | Trang chủ dùng lửa màu cam (`Colors.deepOrange`), Hồ sơ dùng lửa xanh | Chọn một màu, thêm vào `AppColors` (ví dụ `streakOrange`) |
| Màu ngoài bảng màu | `Colors.deepOrange` và vàng `#F2B43A` viết thẳng trong màn hình, không qua `AppColors` | Gom vào `AppColors` |
| Tiêu đề hộp thoại | Hộp thoại "Kết thúc hội thoại?" và "WeeSay cần dùng micro" dùng chữ mảnh mặc định của Material, trong khi tiêu đề màn dùng chữ đậm w800 | Đặt `dialogTheme.titleTextStyle` trong `app_theme.dart` |
| Cỡ chữ | 15 cỡ khác nhau (12, 13, 14, 15, 16, 17, 18, 20, 22, 23, 24, 25, 26, 27, 48), phần lớn viết thẳng `fontSize` | Quy về 5–6 bậc trong `textTheme` |

## Điểm làm tốt

- Màn đồng ý dữ liệu và hộp thoại xin quyền micro: nói rõ dữ liệu gì, để làm gì, xóa ở đâu. Nút đồng ý bị khóa đến khi tích ô. Đúng tinh thần Luật 91/2025.
- Bảng góp ý: điểm tốt nêu trước, lỗi có sửa tối thiểu và giải thích tiếng Việt ngắn. Có chú thích "Nền đậm = đã dùng · viền = chưa dùng" cho chip từ vựng.
- Hộp thoại kết thúc giữa chừng báo số mốc đã xong và trấn an "Phiên vẫn được lưu".
- Chữ phụ `textMuted` và chữ chính `darkGreen` đều đạt độ tương phản.
- Nút ẩn/hiện mật khẩu và nút "Nghe" có `tooltip` (trình đọc màn hình đọc được).

## Ưu tiên sửa

1. **Đổi màu xanh chủ đạo sang tông đậm** (một dòng trong `app_colors.dart`, ảnh hưởng toàn app): sửa được lỗi tương phản lớn nhất. Cần cập nhật cả trang `01 Thiết kế hệ thống` trên Figma cho khớp.
2. **Chấm xanh/vàng thêm hình khác nhau và đậm màu vàng**: đây là tín hiệu chính của chế độ luyện tập, hiện người mù màu đỏ – lục và người nhìn kém khó phân biệt.
3. **Gắn `Semantics` cho nút micro, chấm màu và bong bóng bấm được**: không có thì người dùng trình đọc màn hình không luyện được.

## Đã sửa (10/12/2026)

- Lỗi 1: `AppColors.primaryGreen` đổi `#269B59` → `#1E7E47` (5,08:1 với trắng). Linh vật giữ màu riêng.
- Lỗi 2: chấm trạng thái 22×22 có biểu tượng ✓ / !, vàng đổi sang `AppColors.feedbackAmber` `#B7791F` (3,64:1), vùng chạm 36×36. Chú thích dưới hội thoại ghi rõ "✓ xanh = ổn, ! vàng = có góp ý".
- Lỗi 3: nút micro có `Semantics` (nút, nhãn "Micro", gợi ý "Giữ để nói", nhấp đúp gửi một lượt); mỗi bong bóng đọc "Câu của bạn, ổn / có góp ý", có hành động chạm để xem góp ý.
- Kiểm tra: `flutter analyze` sạch, 14/14 test cũ đạt, test tạm cho nhãn trình đọc màn hình đạt (đã xóa, đề xuất Codex viết lại trong `test/`), xem trên bản web khung 375×812.
- Chưa sửa: các mục mức vừa và nhẹ ở trên; chưa cập nhật màu trên Figma.

## Đã sửa thêm khi làm lại bố cục (10/12/2026)

- Tiêu đề "3 lỗi lặp lại nhiều nhất" đổi thành "Lỗi lặp lại nhiều nhất".
- Nút "Bắt đầu" ở chi tiết tình huống ghim ở đáy màn.
- Lửa chuỗi ngày học cùng một màu `streakOrange #E8590C` (3,58:1) ở trang chủ, hồ sơ, bảng chuỗi.
- Tiêu đề hộp thoại đậm w800 qua `dialogTheme`.
- Viên "Đã học" ở Lộ trình thay bằng ô biểu tượng ✓ / ▶ và chữ nhỏ.
- Thang chữ 6 bậc trong `textTheme`; các màn đã làm lại không còn viết thẳng `fontSize`.
- Màu mới: `heroMint #CDEFD6` (chữ `darkGreen` trên nền này 9,94:1).
