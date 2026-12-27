import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Ghi âm một câu nói bằng micro của máy (FR-CONV-03).
///
/// Khác `speech.dart`: ở đó máy tự nhận dạng một từ trên thẻ từ vựng, còn ở đây
/// chỉ ghi lại âm thanh, máy chủ gửi cho Whisper nhận dạng.
class Recorder {
  final _mic = AudioRecorder();

  /// Cả câu không lúc nào to hơn mức này (dBFS, 0 là to nhất) thì coi là không
  /// nói gì. Phải tự đo vì Whisper nghe im lặng vẫn viết ra "Thank you.", máy
  /// chủ không phân biệt được với một câu thật.
  /// ponytail: mức đặt thấp để không bỏ nhầm người nói nhỏ, mới thử trên máy ảo;
  /// chỉnh lại khi thử với micro thật (PB-52).
  static const _quietest = -45.0;
  double _loudest = -160;
  StreamSubscription<Amplitude>? _meter;

  /// Đã được phép dùng micro chưa; [ask] thì hiện hộp thoại xin quyền của máy.
  Future<bool> allowed({bool ask = false}) => _mic.hasPermission(request: ask);

  /// Một kênh, 16 kHz là đủ vì Whisper cũng đưa âm thanh về mức này trước khi
  /// nghe. Câu 10 giây nặng khoảng 80 KB.
  Future<void> start() async {
    await _mic.start(
      const RecordConfig(sampleRate: 16000, numChannels: 1, bitRate: 64000),
      path: '${(await getTemporaryDirectory()).path}/cau_noi.m4a',
    );
    _loudest = -160;
    await _meter?.cancel();
    _meter = _mic
        .onAmplitudeChanged(const Duration(milliseconds: 100))
        .listen((a) => _loudest = max(_loudest, a.current));
  }

  /// Dừng ghi, trả về nội dung tệp m4a, null khi không nghe thấy tiếng. Tệp trên
  /// máy bị xóa ngay, bản ghi chỉ còn trong bộ nhớ tới khi gửi xong.
  Future<Uint8List?> stop() async {
    await _meter?.cancel();
    debugPrint('Ghi âm: to nhất $_loudest dBFS');
    if (_loudest < _quietest) {
      await _mic.cancel();
      return null;
    }
    final file = File((await _mic.stop())!);
    final audio = await file.readAsBytes();
    await file.delete();
    return audio;
  }

  /// Bỏ câu đang ghi, xóa luôn tệp.
  Future<void> cancel() => _mic.cancel();

  Future<void> dispose() async {
    await _meter?.cancel();
    await _mic.dispose();
  }
}
