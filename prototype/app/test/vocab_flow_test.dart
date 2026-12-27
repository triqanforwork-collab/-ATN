import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:speaking_practice_prototype/core/theme/app_theme.dart';
import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/data/speech.dart';
import 'package:speaking_practice_prototype/models/learning.dart';
import 'package:speaking_practice_prototype/screens/history_screen.dart';
import 'package:speaking_practice_prototype/screens/vocab_path_screen.dart';
import 'package:speaking_practice_prototype/screens/vocab_step_screens.dart';

import 'fake_server.dart';

// PB-62: lộ trình từ vựng, học thẻ, luyện tập, nghe viết.
void main() {
  late List<MethodCall> tts;
  late MockRepository repo;
  late List<VocabLesson> a1;

  setUp(() {
    // Đã xong bài đầu của A1 và A2, đang học dở bài thứ hai của A1.
    SharedPreferences.setMockInitialValues({
      'learning_progress':
          '{"v_a1_greet":15,"v_a1_greet:quiz":100,"v_a1_greet:dictation":87,'
          '"v_a1_family":6,"v_a2_food":15,"v_a2_food:quiz":90}',
    });
    tts = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (
          c,
        ) async {
          tts.add(c);
          return c.method == 'isLanguageAvailable' ? true : 1;
        });
  });

  Object? lastSpoken() => tts.lastWhere((c) => c.method == 'speak').arguments;

  Future<void> show(
    WidgetTester tester,
    Widget Function() screen, {
    Size size = const Size(400, 900),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = FakeServer();
    repo = server.repository();
    await tester.runAsync(() async {
      // Màn Lịch sử hỏi máy chủ các phiên đã luyện nên cần đăng nhập.
      await repo.saveSession(await server.api.login('a', 'b'));
      final path = await repo.getLearningPath();
      a1 = path.vocabLessons.where((l) => l.level == 'A1').toList();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => screen())),
            child: const Text('mở'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    // Đang thấy thì bấm luôn: cuộn lên đầu có thể chui xuống dưới thẻ nổi.
    if (f.hitTestable().evaluate().isEmpty) await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> openPath(WidgetTester tester) =>
      show(tester, () => VocabPathScreen(repository: repo, level: 'A1'));

  /// Trả lời hết đề luyện tập, đúng hoặc sai theo [right].
  Future<void> answerQuiz(
    WidgetTester tester,
    VocabLesson l, {
    required bool right,
  }) async {
    for (var i = 0; i < 10; i++) {
      final toEnglish = find.text('Từ nào có nghĩa là').evaluate().isNotEmpty;
      final w = l.words.firstWhere(
        (w) => find
            .descendant(
              of: find.byType(ListView),
              matching: find.text(toEnglish ? w.meaningVi : w.word),
            )
            .evaluate()
            .isNotEmpty,
      );
      final answer = toEnglish ? w.word : w.meaningVi;
      final options = [
        for (final x in l.words) toEnglish ? x.word : x.meaningVi,
      ].where((o) => find.text(o).evaluate().isNotEmpty);
      await tap(
        tester,
        find.text(right ? answer : options.firstWhere((o) => o != answer)),
      );
      expect(find.text('Đúng rồi!'), right ? findsOneWidget : findsNothing);
      if (!right) expect(find.text('Đáp án: $answer'), findsOneWidget);
      await tap(tester, find.text(i == 9 ? 'Xem kết quả' : 'Câu tiếp'));
    }
  }

  testWidgets('Lộ trình: 1/6 bài, bài khóa báo bài cần xong trước', (
    tester,
  ) async {
    await openPath(tester);
    expect(find.text('1/6 bài'), findsOneWidget);
    expect(find.text('6/15 thẻ'), findsOneWidget);

    await tap(tester, find.text('Số đếm'));
    expect(find.text('Xong bài “Gia đình” trước đã nhé'), findsOneWidget);

    await tap(tester, find.text('Gia đình'));
    expect(find.text('Đã xem 6/15 thẻ'), findsOneWidget);
    expect(find.text('Xem hết 15 thẻ để mở hai phần còn lại'), findsOneWidget);
    await tester.tap(find.text('Luyện tập')); // chưa mở: bấm không đi đâu
    await tester.pumpAndSettle();
    expect(find.text('Học tiếp'), findsOneWidget);
  });

  testWidgets('Học dở vào lại đúng thẻ; xem hết thì mở luyện tập; đạt 80% '
      'mới mở bài sau', (tester) async {
    await openPath(tester);
    final family = a1[1];

    await tap(tester, find.text('Gia đình'));
    await tap(tester, find.text('Học tiếp'));
    expect(find.text(family.words[6].word), findsOneWidget);
    expect(find.text(family.words[6].meaningVi), findsNothing);
    await tap(tester, find.text('Chạm vào thẻ để xem nghĩa'));
    expect(find.text(family.words[6].meaningVi), findsOneWidget);
    expect(find.text('danh từ'), findsOneWidget);
    await tap(tester, find.byTooltip('Nghe câu ví dụ'));
    expect('${lastSpoken()}', contains(family.words[6].example));

    await tap(tester, find.text('Tiếp'));
    await tap(tester, find.byTooltip('Đóng'));
    expect(find.text('7/15 thẻ'), findsOneWidget);

    await tap(tester, find.text('Gia đình'));
    await tap(tester, find.text('Học tiếp'));
    expect(find.text('8/15'), findsOneWidget);
    for (var i = 8; i < 15; i++) {
      await tap(tester, find.text('Tiếp'));
    }
    await tap(tester, find.text('Xong'));
    expect(find.text('Đã xem hết 15 thẻ!'), findsOneWidget);

    await tap(tester, find.text('Luyện tập ngay'));
    await answerQuiz(tester, family, right: false);
    expect(find.text('Cố thêm chút nữa nhé!'), findsOneWidget);
    expect(find.text('0/10'), findsOneWidget);
    expect(isUnlocked(a1, 2, await repo.getLearningProgress()), isFalse);

    await tap(tester, find.text('Làm lại'));
    await answerQuiz(tester, family, right: true);
    expect(find.text('Xong bài Gia đình!'), findsOneWidget);
    expect(find.text('Bài “Số đếm” đã mở'), findsOneWidget);
    await tap(tester, find.text('Về lộ trình'));
    expect(find.text('2/6 bài'), findsOneWidget);
    await tap(tester, find.text('Số đếm'));
    expect(find.text('Bắt đầu học'), findsOneWidget);
  });

  testWidgets('Luyện tập: bấm nhanh hai đáp án chỉ tính một; thoát thì hỏi', (
    tester,
  ) async {
    await show(tester, () => VocabQuizScreen(repository: repo, lesson: a1[0]));
    final options = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(InkWell),
    );
    await tester.tap(options.at(0));
    await tester.tap(options.at(1)); // chưa kịp vẽ lại
    await tester.pumpAndSettle();
    expect(find.text('Câu tiếp'), findsOneWidget);
    expect(find.text('1/10'), findsOneWidget);

    await tap(tester, find.byTooltip('Đóng'));
    await tap(tester, find.text('Làm tiếp'));
    expect(find.text('Câu tiếp'), findsOneWidget);
    await tester.binding.handlePopRoute(); // nút quay lại của Android
    await tester.pumpAndSettle();
    await tap(tester, find.text('Thoát'));
    expect(find.text('mở'), findsOneWidget);
    expect(
      (await repo.getLearningProgress())['${a1[0].id}:quiz'],
      100, // điểm mẫu cũ, không bị ghi đè
    );
  });

  testWidgets('Nghe viết: "thank you", sai thì hiện đáp án, xem đáp án không '
      'tính đúng', (tester) async {
    await show(
      tester,
      () => VocabDictationScreen(
        repository: repo,
        lesson: VocabLesson(
          id: 'x',
          level: 'A1',
          titleVi: 'Thử',
          icon: 'home',
          words: [
            a1[0].words.firstWhere((w) => w.word == 'thank you'),
            a1[3].words.firstWhere((w) => w.word == "o'clock"),
            a1[1].words.first,
          ],
        ),
      ),
    );
    for (var i = 0; i < 3; i++) {
      final spoken = '${lastSpoken()}';
      if (spoken.contains('thank you')) {
        expect(find.text('Từ này có 8 chữ cái'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Thank you');
        await tester.pump();
        await tap(tester, find.text('Kiểm tra'));
        expect(find.text('Đúng rồi!'), findsOneWidget);
      } else if (spoken.contains("o'clock")) {
        await tester.enterText(find.byType(TextField), 'o’clack');
        await tester.pumpAndSettle();
        expect(find.textContaining('bộ gõ tiếng Việt'), findsNothing);
        await tap(tester, find.text('Kiểm tra'));
        expect(find.text("Đáp án: o'clock"), findsOneWidget);
      } else {
        await tester.enterText(find.byType(TextField), 'môther');
        await tester.pumpAndSettle();
        expect(find.textContaining('bộ gõ tiếng Việt'), findsOneWidget);
        await tap(tester, find.text('Nghe chậm'));
        expect(
          tts.lastWhere((c) => c.method == 'setSpeechRate').arguments,
          closeTo(.3, .001),
        );
        await tap(tester, find.text('Xem đáp án'));
        expect(find.text('Đáp án: mother'), findsOneWidget);
      }
      await tap(tester, find.text(i == 2 ? 'Xem kết quả' : 'Từ tiếp'));
    }
    expect(find.text('1/3'), findsOneWidget);
    expect((await repo.getLearningProgress())['x:dictation'], 33);
  });

  group('Mic trên thẻ', () {
    late Completer<HearResult> mic;
    var listens = 0;

    Future<void> openCards(WidgetTester tester) async {
      listens = 0;
      await show(
        tester,
        () => VocabCardsScreen(
          repository: repo,
          lesson: a1[2], // one, two, three...
          listen: () {
            listens++;
            return (mic = Completer<HearResult>()).future;
          },
        ),
      );
    }

    Future<void> hear(
      WidgetTester tester,
      HearStatus s, [
      List<String> heard = const [],
    ]) async {
      mic.complete((status: s, heard: heard));
      await tester.pumpAndSettle();
    }

    testWidgets('Từ chối thì không nghe, vẫn học tiếp', (tester) async {
      await openCards(tester);
      await tap(tester, find.byTooltip('Nói'));
      await tap(tester, find.text('Để sau'));
      expect(listens, 0);
      await tap(tester, find.text('Tiếp'));
      expect(find.text('two'), findsOneWidget);
    });

    testWidgets('Báo đúng, nghe ra từ khác, và lỗi máy không báo là sai', (
      tester,
    ) async {
      await openCards(tester);
      await tap(tester, find.byTooltip('Nói'));
      await tap(tester, find.text('Đồng ý'));
      expect(find.text('Đang nghe…'), findsOneWidget);
      await hear(tester, HearStatus.heard, ['1']);
      expect(find.text('Đúng rồi!'), findsOneWidget);

      await tap(tester, find.byTooltip('Nói lại')); // không hỏi lại
      await hear(tester, HearStatus.heard, ['wine']);
      expect(find.text('Máy nghe thành “wine”'), findsOneWidget);

      for (final (s, text) in [
        (HearStatus.offline, 'mất mạng'),
        (HearStatus.denied, 'quyền dùng micro'),
        (HearStatus.silent, 'chưa nghe rõ'),
        (HearStatus.unavailable, 'chưa nhận được giọng nói'),
      ]) {
        await tap(tester, find.byTooltip('Nói lại'));
        await hear(tester, s);
        expect(find.textContaining(text), findsOneWidget);
        expect(find.textContaining('Máy nghe thành'), findsNothing);
      }
    });

    testWidgets('Đổi thẻ khi đang nghe thì bỏ kết quả cũ', (tester) async {
      await openCards(tester);
      await repo.setMicConsent();
      await tap(tester, find.byTooltip('Nói'));
      await tap(tester, find.text('Tiếp'));
      await hear(tester, HearStatus.heard, ['one']);
      expect(find.text('two'), findsOneWidget);
      expect(find.textContaining('Máy nghe'), findsNothing);
      expect(find.byTooltip('Nói'), findsOneWidget);
    });
  });

  testWidgets('Lịch sử: bấm bài từ vựng mở lộ trình kèm bảng của bài đó', (
    tester,
  ) async {
    await show(
      tester,
      () => Scaffold(
        body: HistoryScreen(repository: repo, onStartPractice: () {}),
      ),
    );
    await tap(tester, find.text('Bài ôn tập'));
    await tap(tester, find.text('Ăn uống'));
    expect(find.text('Bài 1 · 15 từ'), findsOneWidget);
    expect(find.text('Cao nhất 90%'), findsOneWidget);
  });

  // Máy nhỏ và chữ phóng to: tràn chữ thì Flutter báo lỗi, test sẽ trượt.
  testWidgets('Màn 320×568, chữ to 1,3 lần không tràn', (tester) async {
    const small = Size(320, 568);
    Future<void> open(Widget Function() s) =>
        show(tester, s, size: small, textScale: 1.3);

    await open(() => VocabPathScreen(repository: repo, level: 'A1'));
    await tap(tester, find.text('Gia đình'));
    await tap(tester, find.text('Học tiếp'));
    await tap(tester, find.text('Chạm vào thẻ để xem nghĩa'));
    await tester.pumpWidget(const SizedBox());

    await open(() => VocabQuizScreen(repository: repo, lesson: a1[0]));
    await tap(
      tester,
      find
          .descendant(of: find.byType(ListView), matching: find.byType(InkWell))
          .first,
    );
    await tester.pumpWidget(const SizedBox());

    await open(() => VocabDictationScreen(repository: repo, lesson: a1[1]));
    await tap(tester, find.text('Xem đáp án'));
  });
}
