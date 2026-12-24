# Thiết kế lại phần từ vựng của lộ trình ôn tập

Ngày: 25/12/2026 · Mã việc: PB-62 · Trạng thái: sinh viên duyệt 25/12/2026.

Ảnh mẫu (thư mục `Docs/superpowers/mockups/2026-12-25-lo-trinh-tu-vung/`): `6-lo-trinh-chot.png` (lộ trình và bảng chọn bước), `2-hoc-the.png`, `3-luyen-tap.png`.

## Mục đích

Phần từ vựng hiện nay là danh sách chủ đề → danh sách bài 4 từ → lật thẻ, xem hết thẻ là xong. Sinh viên thấy cách tổ chức rối và xấu, và học xong không có bước nào kiểm tra lại. Bản mới: mỗi trình độ là một con đường gồm nhiều bài, mỗi bài một chủ đề khoảng 15–20 từ, học thẻ trước rồi mới luyện.

## Phạm vi

- **Làm:** màn lộ trình theo trình độ, bảng chọn bước, học thẻ (có mic), luyện tập, nghe viết, màn xong bài; 6 bài A1 (92 từ); đổi phông cả app sang Nunito.
- **Không làm:** tab Ngữ pháp và Phát âm IPA; chấm phát âm; ôn lặp lại ngắt quãng (EXT-04); đổi linh vật ở màn khác; backend.
- **Tránh:** giống giao diện Duolingo; làm người học tưởng mic là chấm phát âm.

## Cách học

1. Vào một trình độ thì thấy con đường, tự cuộn tới bài đang học. Các trình độ đều mở sẵn; trong một trình độ thì học lần lượt từng bài.
2. Bấm một bài thì hiện bảng 3 bước: Học thẻ, Luyện tập, Nghe viết. Bài còn khóa thì báo cần xong bài nào trước.
3. **Học thẻ** là bắt buộc. Xem hết thẻ thì mở cả hai bước còn lại. Thoát giữa chừng thì lần sau học tiếp từ thẻ đang dở.
4. **Luyện tập:** 10 câu chọn 1 trong 4, xen kẽ hai chiều (nghĩa → từ và từ → nghĩa), đáp án nhiễu lấy trong cùng bài. Sai thì hiện đáp án đúng rồi đi tiếp. Đúng từ 80% thì bài được tính là xong và mở bài sau; chưa đủ thì làm lại, không giới hạn số lần.
5. **Nghe viết:** nghe từng từ rồi gõ lại, có nghe chậm và số chữ cái; không phân biệt hoa thường. Không nghe ra thì có nút "Xem đáp án" (tính là chưa đúng). Bước này không bắt buộc để mở bài sau.
6. Vòng quanh nút bài có 3 khúc ứng với 3 bước, xong bước nào thì khúc đó vàng. Xong mỗi bước đều tính là hôm nay đã học (chuỗi ngày học).

## Thẻ từ

- Mặt trước: từ, phiên âm, nút nghe, nút nói. Mặt sau: từ loại, nghĩa, câu ví dụ kèm nghĩa và nút nghe câu.
- **Nút nói:** bấm, đọc từ, app hiện "Đúng rồi" hoặc "Máy nghe thành …". Chỉ so từ máy nghe được với từ trên thẻ, không chấm phát âm. Không bắt buộc, không ảnh hưởng tiến độ.
- Máy hay trả "20" cho "twenty", "to" cho "two", nên mỗi từ có thể kèm danh sách cách viết được chấp nhận.
- Lần đầu bấm mic, app giải thích giọng nói được gửi tới dịch vụ nhận giọng nói của máy (Google hoặc Apple) và xin đồng ý; WeeSay không lưu ghi âm. Từ chối thì vẫn học bình thường.
- Máy không hỗ trợ, mất mạng hoặc chưa cấp quyền micro thì báo đúng lý do, không báo là đọc sai.

## Các cách đã cân nhắc

| Phần | Cách chọn | Cách khác và lý do bỏ |
|---|---|---|
| Kiểu lộ trình | Đồng cỏ, tiêu đề là thẻ nổi (sinh viên chọn) | Dấu chân làm nút: bè, khó nhận ra. Mỗi bài một cuộn len: trống, không thấy bước |
| Vẽ con đường | Vẽ bằng code Flutter, cảnh nền lặp lại nên thêm bài không phải vẽ thêm | Ảnh nền có sẵn: nặng, cố định số bài |
| Nhận giọng nói | Dịch vụ có sẵn của máy (`speech_to_text`): miễn phí, chạy được ngay | Whisper qua Groq: cần backend (sprint 4 trở đi), mỗi từ một lần gọi |
| Lưu tiến độ | Giữ chỗ lưu hiện tại, thêm khóa cho từng bước của bài | Cơ sở dữ liệu trên máy: thừa, sau này backend lưu |

## Dữ liệu

- Bỏ một tầng: trước là chủ đề → bài → từ, nay là **bài → từ**. Chủ đề lớn thì tách "Ăn uống 1", "Ăn uống 2".
- Bài thêm biểu tượng. Từ thêm từ loại, nghĩa câu ví dụ, cách viết được chấp nhận (có thể trống).
- A1 có 6 bài: Chào hỏi 15, Gia đình 15, Số đếm 16, Thời gian 15, Đồ ăn 16, Nhà cửa 15 từ. Claude tự soạn từ và câu ví dụ, sinh viên duyệt nội dung.
- A2, B1, B2: gộp từ sẵn có, mỗi trình độ 2 bài 8–12 từ, cho tới khi soạn đủ ở PB-68. Bài ít hơn 10 từ thì số câu luyện tập bằng số từ.
- Tiến độ từ vựng cũ trên máy thử được tính lại vì đơn vị đổi từ "số bài" sang "số thẻ". Chưa có người dùng thật nên không ảnh hưởng ai.

## Thay đổi trong code

- Hai file mới trong `lib/screens/`: màn lộ trình; các màn học của một bài. Một file `lib/data/speech.dart` cho mic. Bỏ `DeckScreen` và `VocabLessonScreen` cũ; tab "Bài ôn tập" trong Lịch sử mở sang màn mới.
- Mèo đủ thân dùng 2 ảnh PNG nền trong suốt xuất từ bản vẽ, đứng yên.
- Thêm gói `speech_to_text` 7.4.0 (bản mới hơn cần Flutter 3.44, máy đang dùng 3.41.7), quyền micro cho Android và iOS.
- Thêm phông Nunito (277 KB, giấy phép OFL, tải từ kho Google Fonts). Ký hiệu phiên âm mà Nunito thiếu thì máy tự dùng phông hệ thống.

## Tài liệu cần sửa

- URD: tiêu chí của UR-29. SRS: FR-LRN-02, 03, 08, 10 và thêm yêu cầu cho luyện tập, nghe viết, mic.
- `AGENTS.md`, `PROGRESS.md`. Google Sheet nội dung lộ trình và mockup Figma sẽ lệch với app; chỉ cập nhật khi sinh viên yêu cầu.

## Kiểm tra

- Test tự động: mở khóa đúng luật (xem hết thẻ, 79% và 80%, bài sau), học tiếp từ thẻ dở, đủ 4 đáp án không trùng, nghe viết với từ có dấu cách và dấu nháy ("thank you", "o'clock"), so từ của mic ("20" và "twenty"), từ chối quyền micro, mở lại app vẫn còn tiến độ.
- Kiểm tra dữ liệu: đủ trường, không trùng mã, A1 mỗi bài 15–20 từ.
- Xem từng màn trên trình duyệt và so với ảnh mẫu. Mic và giọng đọc cần sinh viên thử trên điện thoại thật.
