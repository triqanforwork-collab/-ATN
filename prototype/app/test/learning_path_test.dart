import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:speaking_practice_prototype/core/theme/app_theme.dart';
import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/screens/learning_path_screen.dart';
import 'package:speaking_practice_prototype/screens/lesson_screens.dart';

// PB-63, PB-64: ngữ pháp, IPA, nút nghe, tiến độ không mất. Từ vựng (PB-62)
// kiểm ở vocab_rules_test.dart và vocab_flow_test.dart.
void main() {
  const channel = MethodChannel('flutter_tts');
  late List<MethodCall> calls;
  late bool hasVoice;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls = [];
    hasVoice = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return call.method == 'isLanguageAvailable' ? hasVoice : 1;
        });
  });

  Iterable<Object?> args(String method) =>
      calls.where((c) => c.method == method).map((c) => c.arguments);

  Future<MockRepository> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = MockRepository();
    await tester.runAsync(() async {
      await repo.getLearningPath();
      await repo.getUserProfile();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: LearningPathScreen(repository: repo)),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('Ngữ pháp: đánh dấu đã học được lưu', (tester) async {
    final repo = await open(tester);
    final topic =
        (await repo.getLearningPath()).grammarLevels.last.topics.first;
    await tap(tester, find.text('Ngữ pháp'));
    await tap(tester, find.textContaining('C2 · '));
    await tap(tester, find.text(topic.titleVi));
    await tap(tester, find.byTooltip('Nghe').first);
    expect(args('speak').toString(), contains(topic.examples.first.$1));
    await tap(tester, find.text('Đánh dấu đã học'));
    expect(find.text('Đã học chủ điểm này'), findsOneWidget);
    expect((await MockRepository().getLearningProgress())[topic.id], 1);
  });

  // Nội dung nạp từ Google Sheet nên dò cả 48 chủ điểm, không chỉ một cái.
  testWidgets('Ngữ pháp: máy hẹp, cỡ chữ to không tràn chủ điểm nào', (
    tester,
  ) async {
    final repo = await open(tester);
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final level in (await repo.getLearningPath()).grammarLevels) {
      for (final topic in level.topics) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(topic.id),
            theme: AppTheme.lightTheme,
            home: GrammarTopicScreen(
              repository: repo,
              topic: topic,
              level: level,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: topic.id);
      }
    }
  });

  testWidgets('IPA: đủ 44 âm; máy không có giọng Anh thì báo rõ', (
    tester,
  ) async {
    final repo = await open(tester);
    final groups = (await repo.getLearningPath()).ipaGroups;
    expect(groups.map((g) => g.sounds.length), [12, 8, 24]);
    hasVoice = false;
    await tap(tester, find.text('Phát âm IPA'));
    await tap(tester, find.text(groups.first.nameVi));
    await tap(tester, find.text('/${groups.first.sounds.first.symbol}/'));
    await tap(tester, find.text('Nghe từ ví dụ'));
    expect(args('speak'), isEmpty);
    expect(find.textContaining('Không phát được giọng đọc'), findsOneWidget);
  });

  testWidgets('Xóa dữ liệu học thì mở lại app không hiện lại dữ liệu mẫu', (
    tester,
  ) async {
    final repo = await open(tester);
    await repo.resetLearning();
    expect(await MockRepository().getLearningProgress(), isEmpty);
    expect(await MockRepository().getPracticeDates(), isEmpty);
  });
}
