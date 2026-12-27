import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:speaking_practice_prototype/core/theme/app_theme.dart';
import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/screens/history_screen.dart';
import 'package:speaking_practice_prototype/screens/summary_screen.dart';

import 'fake_server.dart';

// PB-34: lịch sử lấy từ máy chủ, mở lại tổng kết của phiên cũ (FR-SUM-05).
void main() {
  late FakeServer server;
  late bool started;

  Future<MockRepository> openHistory(
    WidgetTester tester, {
    bool offline = false,
  }) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = server.repository();
    await repo.saveSession(await server.api.login('a', 'b'));
    server.calls.clear();
    if (offline) server.error = (0, '', '');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: HistoryScreen(
            repository: repo,
            onStartPractice: () => started = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakeServer();
    started = false;
  });

  testWidgets('Mở phiên cũ: đủ điểm, lỗi, mốc, câu nên nói lại, từng lượt', (
    tester,
  ) async {
    const said = 'I want table for two.';
    final scenario = server.scenarios.first;
    server.ended.addAll([
      sampleSummary(
        id: 8,
        scenario: scenario,
        topErrors: [
          {'type': 'article', 'count': 2, 'example': 'table → a table'},
        ],
        milestones: ['m1', 'm2'],
        retries: [
          {'original': said, 'suggested': 'I want a table for two.'},
        ],
        turns: [
          {...sampleTurn(1, said, 'Sure.'), 'feedback': sampleFeedback()},
        ],
      ),
      // Không câu nào chấm được: để trống, không hiện thành 0 điểm.
      sampleSummary(id: 7, scenario: server.scenarios[1], scores: {}),
    ]);
    final repo = await openHistory(tester);
    expect(find.text('2 phiên đã luyện'), findsOneWidget);
    expect(find.text('Điểm trung bình 72/100'), findsOneWidget);
    expect(find.text('chưa có điểm'), findsOneWidget);
    expect(find.text('27/12/2026 · chế độ luyện tập'), findsNWidgets(2));

    await tester.tap(find.text(scenario['title_vi'] as String));
    await tester.pumpAndSettle();
    expect(server.paths.last, '/sessions/8'); // chỉ xem, không kết thúc lại
    expect(find.textContaining('hoàn thành 2/5 mốc'), findsOneWidget);
    for (final score in ['81', '63', '60', '85', '×2']) {
      expect(find.text(score), findsOneWidget);
    }
    expect(find.text('table → a table'), findsOneWidget);
    expect(find.text('Đã hoàn thành'), findsNWidgets(2));
    expect(find.text('Chưa đạt'), findsNWidgets(3));
    expect(find.text('→ I want a table for two.'), findsOneWidget);
    expect(find.text('Luyện lại'), findsNothing);
    await tester.tap(find.text('Lượt 1 · ổn'));
    await tester.pumpAndSettle();
    expect(find.text('Không có lỗi ngữ pháp'), findsOneWidget);
    await tester.tapAt(const Offset(200, 5));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text(server.scenarios[1]['title_vi'] as String));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có điểm'), findsOneWidget);
    expect(find.text('–'), findsNWidgets(4));
    expect(find.text('Lỗi lặp lại nhiều nhất'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SummaryScreen), findsNothing);
    // Xem lại phiên cũ thì không tính là hôm nay đã học.
    expect(await repo.getPracticeDates(), isEmpty);
  });

  testWidgets(
    'Mất mạng thì báo và thử lại; chưa luyện phiên nào thì mời luyện',
    (tester) async {
      await openHistory(tester, offline: true);
      expect(find.text('Chưa tải được lịch sử'), findsOneWidget);
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Bạn chưa luyện phiên nào'), findsOneWidget);
      await tester.tap(find.text('Chọn tình huống'));
      expect(started, isTrue);
    },
  );
}
