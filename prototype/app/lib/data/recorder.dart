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

  /// Mức gói `record` trả về khi micro không đưa vào tín hiệu nào. Phòng im tới
  /// đâu micro thật cũng có tạp âm, không xuống tới mức này.
  static const _nothing = -160.0;
  double _loudest = _nothing;
  StreamSubscription<Amplitude>? _meter;

  /// Đã được phép dùng micro chưa; [ask] thì hiện hộp thoại xin quyền của máy.
  Future<bool> allowed({bool ask = false}) => _mic.hasPermission(request: ask);

  /// Một kênh, 16 kHz là đủ vì Whisper cũng đưa âm thanh về mức này trước khi
  /// nghe. Đừng tăng [RecordConfig.bitRate] quá 48000: ở 16 kHz iPhone không nén
  /// được mức cao hơn, và gói `record` không báo lỗi mà ghi ra tệp rỗng.
  Future<void> start() async {
    await _mic.start(
      const RecordConfig(sampleRate: 16000, numChannels: 1, bitRate: 32000),
      path: '${(await getTemporaryDirectory()).path}/cau_noi.m4a',
    );
    _loudest = _nothing;
    await _meter?.cancel();
    _meter = _mic
        .onAmplitudeChanged(const Duration(milliseconds: 100))
        .listen((a) => _loudest = max(_loudest, a.current));
  }

  /// Dừng ghi, trả về nội dung tệp m4a, null khi không nghe thấy tiếng, báo lỗi
  /// khi máy không ghi được gì. Tệp trên máy bị xóa ngay, bản ghi chỉ còn trong
  /// bộ nhớ tới khi gửi xong.
  Future<Uint8List?> stop() async {
    await _meter?.cancel();
    debugPrint('Ghi âm: to nhất $_loudest dBFS');
    if (_loudest < _quietest) {
      await _mic.cancel();
      if (_loudest <= _nothing) throw StateError('micro không có tín hiệu');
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
