import 'package:flutter/material.dart';

/// Hệ thống màu sắc thương hiệu WeeSay.
abstract final class AppColors {
  // Đậm hơn bản gốc #269B59 để chữ trắng trên nền xanh và chữ xanh trên nền
  // trắng đạt tương phản 4,5:1 (WCAG 2.1 AA). Đo được 5,08:1.
  static const Color primaryGreen = Color(0xFF1E7E47);
  static const Color secondaryGreen = Color(0xFF8DD9A1);
  static const Color lightMint = Color(0xFFEAF8ED);
  static const Color white = Color(0xFFFFFFFF);
  static const Color darkGreen = Color(0xFF193B2B);
  static const Color softPink = Color(0xFFFFBFCB);

  // Màu bổ trợ được dẫn xuất từ bảng màu chính.
  static const Color textMuted = Color(0xFF5A7366);
  static const Color border = Color(0xFFD5EBD9);
  static const Color inputFill = Color(0xFFF6FCF7);
  static const Color errorRed = Color(0xFFD94B4B);
  static const Color cardShadow = Color(0x14193B2B);

  // Chấm "có góp ý" trong chế độ luyện tập: đủ 3:1 với nền trắng (đo 3,64:1).
  static const Color feedbackAmber = Color(0xFFB7791F);

  // Nền thẻ chính (HeroCard): đậm hơn khối nhóm lightMint một bậc để tách lớp.
  static const Color heroMint = Color(0xFFCDEFD6);

  // Lửa chuỗi ngày học (dùng chung trang chủ, hồ sơ, bảng chuỗi).
  static const Color streakOrange = Color(0xFFE8590C);
}
