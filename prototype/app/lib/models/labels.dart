import 'package:flutter/material.dart';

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

  /// Từ loại trên mặt sau thẻ từ vựng.
  static const partsOfSpeech = {
    'noun': 'danh từ',
    'verb': 'động từ',
    'adjective': 'tính từ',
    'adverb': 'trạng từ',
    'preposition': 'giới từ',
    'number': 'số từ',
    'interjection': 'thán từ',
    'phrase': 'cụm từ',
  };

  /// Biểu tượng của bài trên lộ trình từ vựng.
  static const lessonIcons = {
    'waving_hand': Icons.waving_hand,
    'family_restroom': Icons.family_restroom,
    'pin': Icons.pin,
    'schedule': Icons.watch_later,
    'restaurant': Icons.restaurant,
    'home': Icons.home_rounded,
    'flight': Icons.flight,
    'work': Icons.work,
    'favorite': Icons.favorite,
    'badge': Icons.badge,
    'eco': Icons.eco,
    'storefront': Icons.storefront,
    'shopping_cart': Icons.shopping_cart,
    'person_search': Icons.person_search,
    'groups': Icons.groups,
    'computer': Icons.computer,
    'local_shipping': Icons.local_shipping,
    'handshake': Icons.handshake,
    'person_add': Icons.person_add,
    'task_alt': Icons.task_alt,
    'print': Icons.print,
    'inventory': Icons.inventory,
    'trending_up': Icons.trending_up,
    'school': Icons.school,
    'payments': Icons.payments,
    'medical_services': Icons.medical_services,
    'devices': Icons.devices,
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

  static String day(DateTime d) =>
      '${'${d.day}'.padLeft(2, '0')}/${'${d.month}'.padLeft(2, '0')}/${d.year}';

  /// `2026-11-25` → `25/11/2026`.
  static String date(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
  }
}
