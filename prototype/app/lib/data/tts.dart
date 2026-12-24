import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

final _tts = FlutterTts();

/// Đọc [text] bằng giọng tiếng Anh có sẵn trên máy (FR-LRN-07).
///
/// [speed] lấy từ Cài đặt, 1.0 là tốc độ thường. Trên Android và iOS plugin
/// quy ước 0.5 mới là tốc độ thường, còn trình duyệt dùng 1.0.
/// Máy không đọc được thì báo cho người học, không im lặng bỏ qua.
Future<void> speak(BuildContext context, String text, double speed) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    if (!kIsWeb && await _tts.isLanguageAvailable('en-US') != true) {
      throw StateError('Máy chưa có giọng tiếng Anh');
    }
    await _tts.stop(); // bấm liên tiếp thì đọc lại từ đầu, không xếp hàng
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(kIsWeb ? speed : speed * 0.5);
    await _tts.speak(text);
  } catch (e) {
    debugPrint('TTS lỗi: $e');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Không phát được giọng đọc. Hãy kiểm tra giọng tiếng Anh trong '
            'cài đặt của máy.',
          ),
        ),
      );
  }
}

/// Ngừng đọc, để mic không nghe nhầm giọng của máy.
Future<void> stopSpeaking() async {
  try {
    await _tts.stop();
  } catch (e) {
    debugPrint('TTS lỗi khi dừng: $e');
  }
}
