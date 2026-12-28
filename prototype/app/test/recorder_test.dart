import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speaking_practice_prototype/data/recorder.dart';

// Gói `record` được thay bằng bản giả: không có micro thật, chỉ kiểm tra WeeSay
// đặt cấu hình ghi âm nào và xử lý độ to đo được ra sao.
void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late Directory temp;
  late Map<Object?, Object?> config;
  late double loudness;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('weesay_ghi_am');
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temp.path,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (call) async {
        final args = call.arguments as Map<Object?, Object?>;
        switch (call.method) {
          case 'create':
            messenger.setMockStreamHandler(
              EventChannel('com.llfbandit.record/events/${args['recorderId']}'),
              MockStreamHandler.inline(onListen: (_, _) {}),
            );
          case 'start':
            config = args;
            File(args['path']! as String).writeAsBytesSync([1, 2, 3]);
          case 'isRecording':
            return true;
          case 'getAmplitude':
            return {'current': loudness, 'max': loudness};
          case 'stop':
            return config['path'];
        }
        return null;
      },
    );
  });
  tearDown(() => temp.deleteSync(recursive: true));

  /// Ghi một câu có độ to [dbfs], trả về bản ghi.
  Future<Uint8List?> record(double dbfs) async {
    loudness = dbfs;
    final recorder = Recorder();
    addTearDown(recorder.dispose);
    await recorder.start();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return recorder.stop();
  }

  test('Mức nén nằm trong giới hạn của iPhone', () async {
    await record(-20);
    expect(config['sampleRate'], 16000);
    expect(config['numChannels'], 1);
    // Bộ mã hóa AAC của Apple ở 16 kHz, một kênh chỉ nhận 12 tới 48 kbps.
    expect(config['bitRate'], inInclusiveRange(12000, 48000));
  });

  test('Có tiếng thì trả bản ghi, im lặng thì không', () async {
    expect(await record(-20), [1, 2, 3]);
    expect(await record(-60), isNull);
  });

  test('Micro không ghi được gì là lỗi của máy, không phải im lặng', () {
    expect(record(-160), throwsStateError);
  });
}
