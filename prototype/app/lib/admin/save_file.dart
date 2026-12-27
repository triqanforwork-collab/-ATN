/// Bản dùng ngoài trình duyệt, tức lúc chạy bài kiểm tra: giữ tệp lại để đối
/// chiếu. Trên web thì trình duyệt tải tệp về, xem save_file_web.dart.
final savedFiles = <String, List<int>>{};

void saveFile(String name, List<int> bytes) => savedFiles[name] = bytes;
