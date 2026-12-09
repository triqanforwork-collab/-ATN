# Luật dự án

- Repo có nhiều agent cùng làm. Trước khi làm, đọc `../AGENTS.md` (mục "Phân công agent" và "Quy tắc phối hợp") và `../PROGRESS.md`. Antigravity chỉ sửa phần giao diện được giao ở đó.

- Đặc tả nằm ở `spec/PROTOTYPE.md`. Đọc trước khi làm, và chỉ làm đúng phần được giao trong prompt, không tự làm thêm màn hình hay tính năng khác.
- Flutter/Dart, Material 3. Không thêm package nếu một vài dòng code tự viết là đủ. Muốn thêm package thì hỏi trước.
- Đây là prototype dùng dữ liệu mock: không viết backend, không gọi API AI.
- Không bao giờ đặt API key hay bí mật nào trong code Flutter.
- Giao diện tiếng Việt, chỉ viết hoa chữ đầu câu và tên riêng.
- Code đơn giản, dễ đọc: người viết mới học Flutter. Sau mỗi thay đổi, giải thích ngắn bằng tiếng Việt: tạo/sửa file nào, để làm gì.
- Sau khi làm xong, chạy `flutter analyze` và sửa hết lỗi trước khi báo xong.
