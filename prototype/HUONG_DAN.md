# Hướng dẫn dùng với Antigravity (file này để bạn đọc, không cần đưa cho agent)

## Chuẩn bị
1. Mở thư mục `E:\KMA\DATN\prototype` làm workspace trong Antigravity.
2. Kiểm tra mục Customizations/Rules đã nhận file `.agent/rules/project.md` chưa. Nếu chưa thì dán nội dung file đó vào phần rules của workspace.
3. Cài sẵn Flutter SDK + Android Studio (máy ảo Android) hoặc dùng điện thoại thật, chạy `flutter doctor` cho hết lỗi.
4. Chọn chế độ **Planning**. Mỗi bước: đọc implementation plan → duyệt → chạy thử trên máy → ổn mới sang bước sau.

## Các prompt theo thứ tự

**Bước 1: khung project**
> Đọc `spec/PROTOTYPE.md`. Tạo project Flutter trong thư mục `app/`, copy 3 file JSON trong `spec/` vào `app/assets/mock/`, khai báo trong pubspec. Viết `MockRepository` đọc 3 file đó thành các class Dart. Tạo 5 màn hình rỗng (chỉ có tiêu đề) và điều hướng giữa chúng theo luồng ở mục 3. Chưa làm giao diện chi tiết.

**Bước 2: khảo sát đầu vào**
> Làm màn hình khảo sát đầu vào theo mục 3.1 của `spec/PROTOTYPE.md`.

**Bước 3: trang chủ và chi tiết tình huống**
> Làm trang chủ (mục 3.2) và màn chi tiết tình huống (mục 3.3). Thẻ gợi ý phải hiện lý do gợi ý.

**Bước 4: màn hội thoại**
> Làm màn hội thoại theo mục 3.4, chưa cần bottom sheet góp ý. Giả lập ghi âm như mô tả. Hai chế độ phải khác nhau đúng như đặc tả.

**Bước 5: bottom sheet góp ý**
> Làm bottom sheet góp ý một lượt theo mục 3.5, mở khi bấm chấm xanh/vàng ở chế độ luyện tập.

**Bước 6: tổng kết**
> Làm màn tổng kết theo mục 3.6.

**Bước 7: TTS (tùy chọn)**
> Thêm `flutter_tts` để đọc lời AI bằng giọng en-US khi bong bóng AI xuất hiện, có nút tắt/bật âm thanh.

## Mẹo
- Agent sửa sai hướng: dừng lại, nói rõ cái sai, đừng để nó sửa chồng lên nhiều lần. Nếu rối quá thì quay lại bản trước.
- Sau mỗi bước, tự đọc lại code của màn vừa làm: hỏi agent "giải thích file X làm gì" nếu chưa hiểu. Hội đồng sẽ hỏi code của bạn.
- Muốn đổi dữ liệu mẫu (thêm tình huống, sửa câu) thì sửa file JSON, không cần sửa code.
