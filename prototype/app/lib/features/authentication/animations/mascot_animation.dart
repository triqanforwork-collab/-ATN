import 'package:flutter/material.dart';

/// Các trạng thái biểu cảm tương tác của linh vật mèo WeeSay.
enum MascotExpression {
  idle,
  greeting,
  looking,
  password,
  peeking,
  surprise,
  success,
}

/// Tham số thời gian và đường cong cho các animation của linh vật.
abstract final class MascotAnimations {
  static const Duration lookDuration = Duration(milliseconds: 220);
  static const Duration armCoverDuration = Duration(milliseconds: 380);
  static const Duration peekDuration = Duration(milliseconds: 240);
  static const Duration blinkDuration = Duration(milliseconds: 160);
  static const Duration blinkInterval = Duration(milliseconds: 3400);
  static const Duration waveDuration = Duration(milliseconds: 700);
  static const Duration celebrateDuration = Duration(milliseconds: 620);
  static const Curve defaultCurve = Curves.easeOutCubic;
  static const Curve armCurve = Curves.easeOutBack;
}
