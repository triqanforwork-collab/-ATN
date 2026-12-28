import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

final _tts = FlutterTts();

/// Đổi số mỗi lần đọc hoặc ngừng. Bộ đọc của máy mất một lúc để khởi động, nên
/// trước khi phát phải xem còn cần đọc câu này không: có thể người học đã bấm
/// micro.
int _ticket = 0;

/// Đọc [text] bằng giọng tiếng Anh có sẵn trên máy (FR-LRN-07).
///
/// [speed] lấy từ Cài đặt, 1.0 là tốc độ thường. Trên Android và iOS plugin
/// quy ước 0.5 mới là tốc độ thường, còn trình duyệt dùng 1.0.
/// Máy không đọc được thì báo cho người học, không im lặng bỏ qua.
Future<void> speak(BuildContext context, String text, double speed) async {
  final messenger = ScaffoldMessenger.of(context);
  final ticket = ++_ticket;
  try {
    if (!kIsWeb && await _tts.isLanguageAvailable('en-US') != true) {
      throw StateError('Máy chưa có giọng tiếng Anh');
    }
    await _tts.stop(); // bấm liên tiếp thì đọc lại từ đầu, không xếp hàng
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(kIsWeb ? speed : speed * 0.5);
    if (ticket != _ticket) return;
    // iPhone đang để im lặng thì mặc định tắt luôn giọng đọc, nên chọn kiểu phát
    // như nghe nhạc (máy khác thì gói tự bỏ qua). Đặt lại mỗi lần vì ghi âm đổi
    // sang kiểu khác; chỉ đặt khi còn cần đọc, kẻo cắt ngang câu đang ghi.
    if (!kIsWeb) {
      await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, []);
    }
    if (ticket == _ticket) await _tts.speak(text);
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
  _ticket++;
  try {
    await _tts.stop();
  } catch (e) {
    debugPrint('TTS lỗi khi dừng: $e');
  }
}
