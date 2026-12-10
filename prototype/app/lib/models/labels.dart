/// Nhãn tiếng Việt cho các mã dùng trong dữ liệu (loại lỗi, mục tiêu, chế độ...).
///
/// Dữ liệu (JSON, sau này là API) chỉ chứa mã tiếng Anh như `article`;
/// giao diện tra bảng này để hiển thị. Mã lạ thì hiện nguyên mã.
abstract final class Labels {
  static const errorTypes = {
    'tense': 'Thì động từ',
    'article': 'Mạo từ',
    'sva': 'Hòa hợp chủ ngữ – động từ',
    'preposition': 'Giới từ',
    'word_order': 'Trật tự từ',
    'word_form': 'Dạng từ',
    'plural': 'Số nhiều',
    'other': 'Khác',
  };

  static const goals = {
    'travel': 'Du lịch',
    'interview': 'Phỏng vấn xin việc',
    'work': 'Công việc hằng ngày',
  };

  static const relevance = {
    'relevant': 'Phù hợp',
    'partially_relevant': 'Phù hợp một phần',
    'off_topic': 'Lạc đề',
  };

  /// Tên cấp độ CEFR dùng ở màn Lộ trình ôn tập.
  static const levels = {
    'A1': 'Cơ bản',
    'A2': 'Sơ cấp',
    'B1': 'Tiền trung cấp',
    'B2': 'Trung cấp',
    'C1': 'Cao cấp',
    'C2': 'Thành thạo',
  };

  static String errorType(String code) => errorTypes[code] ?? code;
  static String goal(String code) => goals[code] ?? code;

  static String mode(String code) =>
      code == 'simulation' ? 'chế độ mô phỏng thực tế' : 'chế độ luyện tập';

  /// `2026-11-25` → `25/11/2026`.
  static String date(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
  }
}
