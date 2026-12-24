import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'tts.dart';

/// Kết cục một lần bấm mic. Phân biệt rõ lỗi máy với "nghe ra từ khác" để
/// không báo người học đọc sai khi thật ra là mất mạng hay chưa cấp quyền.
enum HearStatus { heard, silent, denied, offline, unavailable }

typedef HearResult = ({HearStatus status, List<String> heard});

final _stt = SpeechToText();
Completer<HearResult>? _pending;
int _ticket = 0;

const HearResult _silent = (status: HearStatus.silent, heard: []);

/// Nghe một từ tiếng Anh bằng dịch vụ nhận giọng nói có sẵn của máy, trả về
/// các cách máy nghe được. WeeSay không lưu ghi âm.
Future<HearResult> listenOnce() async {
  await cancelListening();
  final ticket = _ticket;
  await stopSpeaking();
  try {
    final ready = await _stt.initialize(
      options: [SpeechToText.androidNoBluetooth],
    );
    if (ticket != _ticket) return _silent;
    if (!ready) {
      final allowed = await _stt.hasPermission;
      return (
        status: allowed ? HearStatus.unavailable : HearStatus.denied,
        heard: const <String>[],
      );
    }
    final done = _pending = Completer<HearResult>();
    void finish(HearResult r) {
      if (!done.isCompleted) done.complete(r);
    }

    var heard = <String>[];
    HearResult result() =>
        heard.isEmpty ? _silent : (status: HearStatus.heard, heard: heard);
    _stt.errorListener = (e) =>
        finish((status: hearStatusOf(e.errorMsg), heard: const []));
    _stt.statusListener = (s) {
      if (s == SpeechToText.doneStatus) finish(result());
    };
    await _stt.listen(
      onResult: (r) {
        heard = [
          for (final a in r.alternates)
            if (a.recognizedWords.trim().isNotEmpty) a.recognizedWords.trim(),
        ];
        if (r.finalResult) finish(result());
      },
      listenOptions: SpeechListenOptions(
        localeId: 'en-US',
        listenFor: const Duration(seconds: 6),
        pauseFor: const Duration(seconds: 3),
        cancelOnError: true,
      ),
    );
    // Có máy không báo gì khi người học im lặng: tự kết thúc.
    return await done.future.timeout(
      const Duration(seconds: 10),
      onTimeout: result,
    );
  } catch (e) {
    debugPrint('Mic lỗi: $e');
    return (status: HearStatus.unavailable, heard: const <String>[]);
  }
}

/// Bỏ lần nghe đang dở (qua thẻ khác, thoát màn).
Future<void> cancelListening() async {
  _ticket++;
  final p = _pending;
  _pending = null;
  if (p == null) return;
  if (!p.isCompleted) p.complete(_silent);
  await _stt.cancel();
}

/// Đổi mã lỗi của Android/iOS (`error_...`) và trình duyệt sang [HearStatus].
HearStatus hearStatusOf(String error) => switch (error) {
  'error_permission' ||
  'error_speech_recognizer_request_not_authorized' ||
  'not-allowed' ||
  'service-not-allowed' => HearStatus.denied,
  'error_network' ||
  'error_network_timeout' ||
  'error_server' ||
  'error_server_disconnected' ||
  'network' => HearStatus.offline,
  'error_no_match' ||
  'error_speech_timeout' ||
  'error_busy' ||
  'error_client' ||
  'error_retry' ||
  'error_request_cancelled' ||
  'no-speech' ||
  'aborted' => HearStatus.silent,
  _ => HearStatus.unavailable,
};
