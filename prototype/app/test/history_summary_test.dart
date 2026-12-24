import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:speaking_practice_prototype/core/theme/app_theme.dart';
import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/screens/history_screen.dart';
import 'package:speaking_practice_prototype/screens/summary_screen.dart';

// FR-SUM-05 (UR-19): mở lại tổng kết của phiên cũ từ Lịch sử.
void main() {
  Future<MockRepository> openHistory(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = MockRepository();
    // Nạp trước ở ngoài đồng hồ giả của test để màn dựng được ngay.
    await tester.runAsync(() async {
      await repo.getUserProfile();
      await repo.getScenarios();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: HistoryScreen(repository: repo, onStartPractice: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('Phiên mô phỏng cũ: đúng điểm, mốc và xem lại được từng lượt', (
    tester,
  ) async {
    final repo = await openHistory(tester);
    await tester.tap(find.text('Phỏng vấn xin việc'));
    await tester.pumpAndSettle();

    expect(find.text('Điểm trung bình 61/100'), findsOneWidget);
    expect(find.textContaining('hoàn thành 4/5 mốc'), findsOneWidget);
    expect(find.text('Luyện lại'), findsNothing);
    expect(find.text('Về trang chủ'), findsNothing);

    await tester.tap(find.text('Lượt 2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('as an intern'), findsWidgets);
    await tester.tapAt(const Offset(200, 5));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SummaryScreen), findsNothing);
    expect(find.text('Lịch sử'), findsOneWidget);
    // Chỉ xem lại thì không được bật gợi ý lên trình độ.
    expect(repo.levelUpPending, isFalse);
  });

  testWidgets('Phiên luyện tập cũ: điểm khớp với dòng lịch sử', (tester) async {
    await openHistory(tester);
    expect(find.text('68'), findsOneWidget);
    await tester.tap(find.text('Gọi món ở nhà hàng'));
    await tester.pumpAndSettle();
    expect(find.text('Điểm trung bình 68/100'), findsOneWidget);
  });
}
