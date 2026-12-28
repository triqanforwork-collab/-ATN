import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:speaking_practice_prototype/core/theme/app_theme.dart';
import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/models/scenario.dart';
import 'package:speaking_practice_prototype/screens/common_widgets.dart';
import 'package:speaking_practice_prototype/screens/home_screen.dart';

import 'fake_server.dart';

// PB-30: danh sách và chi tiết tình huống lấy từ máy chủ, chọn chế độ.
void main() {
  late FakeServer server;
  late MockRepository repo;

  Future<void> openHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: HomeScreen(repository: repo)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  bool selected(WidgetTester tester, String title) => tester
      .widget<OptionCard>(
        find.ancestor(of: find.text(title), matching: find.byType(OptionCard)),
      )
      .selected;

  setUp(() async {
    server = FakeServer();
    repo = server.repository();
    await repo.saveSession(await server.api.login('a', 'b'));
    await repo.saveSurvey(sampleSurvey);
  });

  testWidgets('Danh sách đủ 15 tình huống, kèm trình độ và số từ mục tiêu', (
    tester,
  ) async {
    await openHome(tester);
    await tap(tester, 'Tất cả (15)');
    expect(find.byType(ScenarioPill), findsNWidgets(15));
    expect(find.text('A2 · 5 mốc · 5 từ mục tiêu'), findsWidgets);
  });

  testWidgets('Chi tiết đúng với dữ liệu máy chủ; đổi được chế độ, chọn sẵn '
      'chế độ mặc định', (tester) async {
    repo.defaultMode = PracticeMode.simulation;
    await openHome(tester);
    await tap(tester, 'Gọi món ở nhà hàng');
    expect(server.calls.last.$1, '/scenarios/restaurant_order');
    final s = server.scenarios.first;
    expect(find.text(s['ai_role'] as String), findsOneWidget);
    expect(find.text(s['user_role'] as String), findsOneWidget);
    for (final word in s['target_vocab'] as List) {
      expect(find.text(word as String), findsOneWidget);
    }
    for (final m in s['milestones'] as List) {
      expect(find.text((m as Map)['description_vi'] as String), findsOneWidget);
    }
    expect(find.textContaining('Sau mỗi câu hiện chấm'), findsOneWidget);
    expect(
      find.textContaining('Không hiện góp ý khi đang nói'),
      findsOneWidget,
    );
    expect(selected(tester, 'Chế độ mô phỏng thực tế'), isTrue);
    await tap(tester, 'Chế độ luyện tập');
    expect(selected(tester, 'Chế độ luyện tập'), isTrue);
    expect(selected(tester, 'Chế độ mô phỏng thực tế'), isFalse);
  });

  testWidgets('Luyện xong bấm Về trang chủ: đóng cả danh sách Tất cả', (
    tester,
  ) async {
    await openHome(tester);
    await tap(tester, 'Tất cả (15)');
    await tap(tester, 'Gọi món ở nhà hàng');
    final detail = tester.element(find.text('Chi tiết tình huống'));
    Navigator.of(detail).pop(true); // như khi màn tổng kết trả về
    await tester.pumpAndSettle();
    expect(find.text('Hôm nay luyện gì?'), findsOneWidget);
    expect(find.text('Tất cả tình huống'), findsNothing);
  });

  testWidgets('Lỗi thì báo và thử lại được: trang chủ, chi tiết', (
    tester,
  ) async {
    server.error = (0, '', '');
    await openHome(tester);
    expect(find.text('Chưa tải được trang chủ'), findsOneWidget);
    await tap(tester, 'Thử lại');
    // Quản trị viên vừa ẩn tình huống này.
    final hidden = server.scenarios.removeAt(0);
    await tap(tester, 'Gọi món ở nhà hàng');
    expect(find.text('Chưa mở được tình huống'), findsOneWidget);
    expect(find.text('Không tìm thấy.'), findsOneWidget);
    server.scenarios.insert(0, hidden);
    await tap(tester, 'Thử lại');
    expect(find.text('Các mốc cần đạt (5)'), findsOneWidget);
  });

  testWidgets('Máy chủ chưa có tình huống nào thì nói rõ', (tester) async {
    server.scenarios = [];
    await openHome(tester);
    expect(find.text('Chưa có tình huống nào'), findsOneWidget);
  });

  testWidgets('Tình huống đúng trình độ bị ẩn: vẫn gợi ý theo mục tiêu nhưng '
      'không nói là hợp trình độ', (tester) async {
    await openHome(tester);
    expect(
      find.textContaining('Hợp mục tiêu phỏng vấn xin việc và trình độ B1'),
      findsOneWidget,
    );
    server.scenarios.removeWhere(
      (s) => s['goal'] == 'interview' && s['level'] == 'B1',
    );
    await tester.pumpWidget(const SizedBox());
    await openHome(tester);
    expect(find.textContaining('mục tiêu phỏng vấn'), findsOneWidget);
    expect(find.textContaining('trình độ B1'), findsNothing);
  });
}
