import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:speaking_practice_prototype/core/theme/app_theme.dart';
import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/data/recorder.dart';
import 'package:speaking_practice_prototype/models/scenario.dart';
import 'package:speaking_practice_prototype/screens/conversation_screen.dart';

import 'fake_server.dart';

/// Micro giả: ghi lại các lệnh đã nhận.
class FakeRecorder implements Recorder {
  final List<String> log = [];
  bool permitted = true;
  bool silent = false;

  /// Người học bấm gì ở hộp thoại xin quyền của máy.
  bool willPermit = true;

  @override
  Future<bool> allowed({bool ask = false}) async {
    if (ask) permitted = willPermit;
    return permitted;
  }

  @override
  Future<void> start() async => log.add('start');
  @override
  Future<Uint8List?> stop() async {
    log.add('stop');
    return silent ? null : Uint8List.fromList([1, 2, 3]);
  }

  @override
  Future<void> cancel() async => log.add('cancel');
  @override
  Future<void> dispose() async {}
}

// PB-31: luyện nói bằng giọng, từ câu mở đầu tới lúc kết thúc.
void main() {
  const heard = 'I want table for two.';
  const reply = 'Sure! Follow me, please.';
  final mic = find.byKey(const ValueKey('mic'));

  late FakeServer server;
  late MockRepository repo;
  late FakeRecorder recorder;
  late List<String> spoken;
  late Object? result;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = FakeServer();
    repo = server.repository();
    recorder = FakeRecorder();
    spoken = [];
    result = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (
          c,
        ) async {
          if (c.method == 'speak') spoken.add(c.arguments as String);
          return c.method == 'isLanguageAvailable' ? true : 1;
        });
    await repo.saveSession(await server.api.login('a', 'b'));
    server.calls.clear();
  });

  Future<void> open(
    WidgetTester tester, {
    PracticeMode mode = PracticeMode.practice,
  }) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scenario = Scenario.fromJson(server.scenarios.first);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await Navigator.of(context).push(
              MaterialPageRoute<bool>(
                builder: (_) => ConversationScreen(
                  repository: repo,
                  scenario: scenario,
                  mode: mode,
                  recorder: recorder,
                ),
              ),
            ),
            child: const Text('mở'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
  }

  /// Giữ nút micro [hold] giây rồi thả. Đồng hồ thật nên chờ bằng runAsync.
  Future<void> say(WidgetTester tester, {int holdMs = 600}) async {
    final finger = await tester.startGesture(tester.getCenter(mic));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: holdMs)),
    );
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
  }

  Iterable<String?> turnNumbers() => server.calls
      .where((c) => c.$1.endsWith('/turns'))
      .map((c) => c.$2['turn_no'] as String?);

  testWidgets('Câu mở đầu, giữ nút để nói, hiện câu đã nhận dạng và lời đáp, '
      'đọc lời đáp, đếm mốc', (tester) async {
    server.turns.add(sampleTurn(1, heard, reply));
    server.feedback[1] = null; // còn đang chấm
    await open(tester);
    final opening = server.scenarios.first['opening_line'] as String;
    expect(find.text(opening), findsOneWidget);
    expect(spoken, [opening]);
    expect(find.text('0/5'), findsOneWidget);

    server.delay = const Duration(milliseconds: 300);
    final finger = await tester.startGesture(tester.getCenter(mic));
    await tester.pump();
    expect(find.text('Đang nghe… thả ra để gửi'), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await finger.up();
    await tester.pump();
    await tester.pump();
    expect(find.text('Đang xử lý…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Đang xử lý…'), findsNothing);
    expect(find.text(heard), findsOneWidget);
    expect(find.text(reply), findsOneWidget);
    expect(spoken.last, reply);
    expect(find.text('0/5'), findsOneWidget);

    // AI chấm xong ở lần hỏi sau: số mốc tăng.
    server.feedback[1] = sampleFeedback(milestones: ['m1', 'm2']);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('2/5'), findsOneWidget);
    expect(turnNumbers(), ['1']);
  });

  testWidgets('Tắt giọng đọc thì lời đáp không đọc nữa', (tester) async {
    server.turns.add(sampleTurn(1, heard, reply));
    server.feedback[1] = sampleFeedback();
    await open(tester);
    await tester.tap(find.byTooltip('Tắt giọng đọc'));
    await tester.pumpAndSettle();
    await say(tester);
    expect(find.text(reply), findsOneWidget);
    expect(spoken, hasLength(1)); // chỉ câu mở đầu
    expect(find.byTooltip('Bật giọng đọc'), findsOneWidget);
  });

  testWidgets('Chạm nhầm nút, không nghe thấy lời nói: không tính lượt', (
    tester,
  ) async {
    await open(tester);
    await say(tester, holdMs: 0);
    expect(recorder.log, ['start', 'cancel']);
    expect(find.textContaining('giữ nút trong lúc nói'), findsOneWidget);
    expect(turnNumbers(), isEmpty);

    recorder.silent = true;
    await say(tester);
    expect(find.textContaining('Mình chưa nghe rõ'), findsOneWidget);
    expect(turnNumbers(), isEmpty); // im lặng thì không gửi đi

    recorder.silent = false;
    server.turns.add((422, 'no_speech'));
    await say(tester);
    expect(find.text('Lỗi no_speech.'), findsOneWidget);
    expect(find.text('Gửi lại'), findsNothing);
    expect(find.text('Giữ để nói'), findsOneWidget);
  });

  testWidgets('Mất mạng: giữ bản ghi, gửi lại đúng câu đó; nói câu khác thì '
      'là lượt mới', (tester) async {
    await open(tester);
    server.error = (0, '', '');
    await say(tester);
    expect(find.text('Chưa xử lý được câu này'), findsOneWidget);
    expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);

    server.turns.add((503, 'stt_unavailable'));
    await tester.tap(find.text('Gửi lại'));
    await tester.pumpAndSettle();
    expect(find.text('Lỗi stt_unavailable.'), findsOneWidget);
    expect(turnNumbers(), ['1', '1']);

    await tester.tap(find.text('Nói câu khác'));
    await tester.pumpAndSettle();
    server.turns.add(sampleTurn(2, heard, reply));
    server.feedback[2] = sampleFeedback();
    await say(tester);
    expect(find.text(reply), findsOneWidget);
    expect(turnNumbers(), ['1', '1', '2']);
  });

  testWidgets('Mọi mô hình AI lỗi: hiện câu đã lưu, gửi lại chỉ gọi phần còn '
      'thiếu', (tester) async {
    await open(tester);
    server.turns.add((503, 'llm_unavailable'));
    await say(tester);
    expect(find.text(heard), findsOneWidget);
    expect(find.text('Lỗi llm_unavailable.'), findsOneWidget);
    expect(spoken, hasLength(1)); // không có lời đáp giả nào

    server.turns.add(sampleTurn(1, heard, reply));
    server.feedback[1] = sampleFeedback(milestones: ['m1']);
    await tester.tap(find.text('Gửi lại'));
    await tester.pumpAndSettle();
    expect(server.paths, contains('/turns/1/retry'));
    expect(turnNumbers(), ['1']);
    expect(find.text(heard), findsOneWidget);
    expect(find.text(reply), findsOneWidget);
    expect(find.text('Chưa xử lý được câu này'), findsNothing);
    expect(find.text('1/5'), findsOneWidget);
  });

  testWidgets('Xin quyền micro: từ chối thì chỉ đường, cho phép thì nói được', (
    tester,
  ) async {
    recorder
      ..permitted = false
      ..willPermit = false;
    await open(tester);
    await say(tester);
    expect(find.text('WeeSay cần dùng micro'), findsOneWidget);
    await tester.tap(find.text('Cho phép'));
    await tester.pumpAndSettle();
    expect(find.textContaining('trong Cài đặt của máy'), findsOneWidget);
    expect(recorder.log, isEmpty);

    recorder.willPermit = true;
    await say(tester);
    await tester.tap(find.text('Cho phép'));
    await tester.pumpAndSettle();
    server.turns.add(sampleTurn(1, heard, reply));
    server.feedback[1] = sampleFeedback();
    await say(tester);
    expect(find.text(reply), findsOneWidget);
  });

  testWidgets('Đủ mốc thì gợi ý kết thúc; chưa đủ thì hỏi lại', (tester) async {
    server.turns.add(sampleTurn(1, heard, reply));
    server.feedback[1] = sampleFeedback(milestones: ['m1']);
    await open(tester);
    await say(tester);
    await tester.binding.handlePopRoute(); // nút quay lại của máy
    await tester.pumpAndSettle();
    expect(find.textContaining('mới hoàn thành 1/5 mốc'), findsOneWidget);
    await tester.tap(find.text('Nói tiếp'));
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsOneWidget);

    server.turns.add(sampleTurn(2, 'Bye.', 'Goodbye!'));
    server.feedback[2] = sampleFeedback(milestones: ['m2', 'm3', 'm4', 'm5']);
    await say(tester);
    expect(find.text('Bạn đã hoàn thành cả 5 mốc!'), findsOneWidget);
    expect(find.text('5/5'), findsOneWidget);
    // PB-34: mở tổng kết; mất mạng thì thử lại được, chưa về vội.
    server.ended.add(sampleSummary(scenario: server.scenarios.first));
    server.error = (0, '', '');
    await tester.tap(find.text('Xem tổng kết'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lấy được tổng kết'), findsOneWidget);
    expect(await repo.getPracticeDates(), isEmpty);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Điểm trung bình 72/100'), findsOneWidget);
    expect(await repo.getPracticeDates(), hasLength(1));
    await tester.tap(find.text('Về trang chủ'));
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsNothing);
    expect(result, isTrue);
  });

  // PB-32: chấm xanh, vàng và góp ý chi tiết.
  testWidgets('Đang chấm, rồi chấm vàng; bấm chấm mở góp ý đúng thứ tự', (
    tester,
  ) async {
    server.turns.add(sampleTurn(1, heard, reply));
    server.feedback[1] = null;
    await open(tester);
    await say(tester);
    expect(find.byKey(const ValueKey('dot-pending')), findsOneWidget);

    server.feedback[1] = sampleFeedback(
      ok: false,
      errors: [
        for (final (span, correction, type, why) in [
          ('table', 'a table', 'article', 'Danh từ số ít cần mạo từ.'),
          ('two', 'two people', 'other', 'Nói rõ là hai người.'),
        ])
          {
            'span': span,
            'correction': correction,
            'type': type,
            'explanation_vi': why,
          },
      ],
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dot-hints')));
    await tester.pumpAndSettle();

    // FR-FB-03: điểm làm tốt, ngữ pháp, mức độ phù hợp, từ vựng, độ trôi chảy.
    final tops = [
      for (final title in [
        'Điểm làm tốt',
        'Ngữ pháp · 2 lỗi',
        'Mức độ phù hợp',
        'Từ vựng mục tiêu',
        'Độ trôi chảy',
      ])
        tester.getTopLeft(find.text(title)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('table'), findsOneWidget);
    expect(find.text('a table'), findsOneWidget);
    expect(find.text('Mạo từ · Danh từ số ít cần mạo từ.'), findsOneWidget);
  });

  testWidgets('Câu đúng: chấm xanh, ghi rõ không có lỗi', (tester) async {
    server.turns.add(sampleTurn(1, 'Two, please.', reply));
    server.feedback[1] = sampleFeedback();
    await open(tester);
    await say(tester);
    await tester.tap(find.byKey(const ValueKey('dot-good')));
    await tester.pumpAndSettle();
    expect(find.text('Không có lỗi ngữ pháp'), findsOneWidget);
  });

  testWidgets('Không chấm được: báo rõ, bấm chấm để chấm lại', (tester) async {
    server.turns.add(sampleTurn(1, heard, reply));
    await open(tester); // không khai báo góp ý: máy chủ giả trả 503
    await say(tester);
    final failed = find.byKey(const ValueKey('dot-failed'));
    expect(failed, findsOneWidget);
    expect(find.byKey(const ValueKey('dot-good')), findsNothing);

    server.turns.add(sampleTurn(1, heard, reply));
    server.feedback[1] = sampleFeedback();
    await tester.tap(failed);
    await tester.pumpAndSettle();
    expect(server.paths, contains('/turns/1/retry'));
    expect(find.byKey(const ValueKey('dot-good')), findsOneWidget);
    expect(find.text(heard), findsOneWidget);
  });

  // PB-33: chế độ mô phỏng thực tế.
  testWidgets('Mô phỏng: lúc nói không hiện chấm hay góp ý, vẫn đếm mốc; tổng '
      'kết có đủ lượt, bấm từng lượt xem được góp ý', (tester) async {
    final errors = [
      {
        'span': 'table',
        'correction': 'a table',
        'type': 'article',
        'explanation_vi': 'Danh từ số ít cần mạo từ.',
      },
    ];
    final graded = sampleFeedback(
      ok: false,
      errors: errors,
      milestones: ['m1'],
    );
    server.turns.addAll([
      sampleTurn(1, heard, reply),
      sampleTurn(2, 'Thank you.', 'Here is the menu.'),
    ]);
    server.feedback[1] = graded; // lượt 2 không chấm được
    await open(tester, mode: PracticeMode.simulation);
    await say(tester);
    await say(tester);
    expect(find.text('1/5'), findsOneWidget);
    expect(server.paths, contains('/turns/1/feedback'));
    final dots = find.byWidgetPredicate(
      (w) => '${w.key}'.contains('dot-'),
      description: 'chấm cạnh câu',
    );
    expect(dots, findsNothing);
    expect(find.textContaining('Bấm chấm'), findsNothing);
    await tester.tap(find.text(heard));
    await tester.pumpAndSettle();
    expect(find.text('Góp ý câu của bạn'), findsNothing);

    server.ended.add(
      sampleSummary(
        mode: 'simulation',
        scenario: server.scenarios.first,
        milestones: ['m1'],
        turns: [
          {...sampleTurn(1, heard, reply), 'feedback': graded},
          {...sampleTurn(2, 'Thank you.', 'Here…'), 'feedback': null},
        ],
      ),
    );
    await tester.tap(find.text('Kết thúc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kết thúc').last); // mới 1/5 mốc nên hỏi lại
    await tester.pumpAndSettle();
    expect(find.text('Lượt 1 · có góp ý'), findsOneWidget);
    expect(find.text('Lượt 2 · chưa chấm được'), findsOneWidget);
    expect(find.textContaining('chưa chấm được 1/2 câu'), findsOneWidget);
    await tester.tap(find.text('Lượt 1 · có góp ý'));
    await tester.pumpAndSettle();
    expect(find.text('Mạo từ · Danh từ số ít cần mạo từ.'), findsOneWidget);
    await tester.tapAt(const Offset(200, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Luyện lại'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('Chưa bắt đầu được phiên thì báo và thử lại', (tester) async {
    server.error = (503, 'db_unavailable', 'Máy chủ chưa sẵn sàng.');
    await open(tester);
    expect(find.text('Máy chủ chưa sẵn sàng.'), findsOneWidget);
    expect(mic, findsNothing);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Giữ để nói'), findsOneWidget);
    // Chưa nói câu nào mà thoát bằng nút quay lại của máy: không có tổng kết,
    // máy chủ được báo để xóa phiên.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('mở'), findsOneWidget);
    expect(server.paths.last, '/sessions/31/end');
    expect(await repo.getPracticeDates(), isEmpty);
    expect(result, isNull);
  });

  testWidgets('Kết thúc lúc câu cuối đang gửi: lời đáp tới sau không đọc lên '
      'ở trang tổng kết', (tester) async {
    server.turns.add(sampleTurn(1, heard, reply));
    await open(tester);
    spoken.clear();
    server.delay = const Duration(seconds: 2);
    final finger = await tester.startGesture(tester.getCenter(mic));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await finger.up();
    await tester.pump();
    await tester.pump();
    expect(find.text('Đang xử lý…'), findsOneWidget);
    await tester.tap(find.text('Kết thúc'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Kết thúc'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tổng kết'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // lời đáp về tới
    await tester.pump(const Duration(seconds: 3)); // góp ý về tới
    await tester.pumpAndSettle();
    expect(spoken, isEmpty);
  });

  testWidgets('Kết thúc lúc micro đang ghi (dùng TalkBack): micro tắt ngay', (
    tester,
  ) async {
    server.turns.add(sampleTurn(1, heard, reply));
    server.feedback[1] = sampleFeedback();
    await open(tester);
    await say(tester);
    recorder.log.clear();
    final semantics = tester.ensureSemantics();
    tester.semantics.tap(find.semantics.byLabel('Micro'));
    await tester.pumpAndSettle();
    expect(recorder.log, ['start']);
    await tester.tap(find.text('Kết thúc'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Kết thúc'));
    await tester.pumpAndSettle();
    expect(find.text('Tổng kết'), findsOneWidget);
    expect(recorder.log, ['start', 'cancel']);
    semantics.dispose();
  });
}
