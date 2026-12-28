import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:speaking_practice_prototype/core/theme/app_theme.dart';
import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/screens/consent_screen.dart';
import 'package:speaking_practice_prototype/screens/conversation_screen.dart';
import 'package:speaking_practice_prototype/screens/home_screen.dart';
import 'package:speaking_practice_prototype/screens/profile_screen.dart';
import 'package:speaking_practice_prototype/screens/survey_screen.dart';

import 'fake_server.dart';

// PB-29: khảo sát đầu vào và đồng ý xử lý dữ liệu, lưu trên máy chủ.
void main() {
  late FakeServer server;
  late MockRepository repo;

  Future<void> open(
    WidgetTester tester,
    Widget Function(MockRepository) screen,
  ) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: screen(repo)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  setUp(() async {
    server = FakeServer();
    repo = server.repository();
    await repo.saveSession(await server.api.login('a', 'b'));
    server.calls.clear();
  });

  testWidgets('Lần đầu: đủ 5 bước, quay lại vẫn giữ lựa chọn, lưu xong thì hỏi '
      'đồng ý; để sau thì chưa luyện được', (tester) async {
    await open(tester, (r) => SurveyScreen(repository: r));
    expect(find.text('Bước 1/5'), findsOneWidget);
    final next = find.widgetWithText(FilledButton, 'Tiếp tục');
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    await tap(tester, 'B2');
    await tap(tester, 'Tiếp tục');
    await tap(tester, 'Công việc hằng ngày');
    await tap(tester, 'Quay lại');
    // Vẫn còn B2 nên bấm Tiếp tục được ngay, mục tiêu cũng còn.
    await tap(tester, 'Tiếp tục');
    await tap(tester, 'Tiếp tục');
    expect(find.text('Bước 3/5'), findsOneWidget);
    await tap(tester, 'Bỏ qua');
    await tap(tester, '10 phút');
    await tap(tester, 'Tiếp tục');
    expect(find.text('Bước 5/5'), findsOneWidget);
    await tap(tester, 'Mạo từ');
    await tap(tester, 'Thiếu từ vựng');

    // Mất mạng: báo lỗi, ở lại, không mất lựa chọn.
    server.error = (0, '', '');
    await tap(tester, 'Hoàn thành');
    expect(find.textContaining('Không kết nối được máy chủ'), findsOneWidget);
    expect(repo.savedSession!.surveyCompleted, isFalse);

    await tap(tester, 'Hoàn thành');
    expect(server.calls.last.$1, '/me/survey');
    expect(server.calls.last.$2, {
      'level': 'B2',
      'goal': 'work',
      'field': '',
      'minutes_per_day': 10,
      'self_weaknesses': ['article', 'vocab'],
    });
    expect(find.byType(ConsentScreen), findsOneWidget);
    await tap(tester, 'Để sau');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('GỢI Ý CHO BẠN · B2'), findsOneWidget);
    expect(
      find.textContaining('mục tiêu công việc hằng ngày và trình độ B2'),
      findsOneWidget,
    );

    // Chưa đồng ý thì bấm luyện chỉ mở lại màn đồng ý.
    await tap(tester, 'Luyện ngay');
    await tap(tester, 'Bắt đầu');
    expect(find.byType(ConsentScreen), findsOneWidget);
    await tap(tester, 'Để sau');
    expect(find.byType(ConversationScreen), findsNothing);
  });

  testWidgets('Làm lại trong Cài đặt: chọn sẵn câu cũ, không hỏi đồng ý nữa, '
      'gợi ý đổi theo', (tester) async {
    await repo.saveSurvey(sampleSurvey);
    await repo.giveConsent();
    await open(tester, (r) => SettingsScreen(repository: r));
    await tap(tester, 'Làm lại khảo sát đầu vào');
    await tap(tester, 'A2');
    for (var i = 0; i < 4; i++) {
      await tap(tester, 'Tiếp tục');
    }
    await tap(tester, 'Hoàn thành');
    final sent = server.calls.lastWhere((c) => c.$1 == '/me/survey').$2;
    expect(sent, {...sampleSurvey.toJson(), 'level': 'A2'});
    expect(find.byType(ConsentScreen), findsNothing);
    expect(repo.consentGiven, isTrue);
    expect(find.text('GỢI Ý CHO BẠN · A2'), findsOneWidget);
    expect(
      find.textContaining('phỏng vấn xin việc và trình độ A2'),
      findsOneWidget,
    );
  });

  testWidgets('Nút quay lại của máy: lùi một bước, không thoát khảo sát', (
    tester,
  ) async {
    await open(tester, (r) => SurveyScreen(repository: r));
    await tap(tester, 'B2');
    await tap(tester, 'Tiếp tục');
    expect(find.text('Bước 2/5'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Bước 1/5'), findsOneWidget);
    await tap(tester, 'Tiếp tục'); // B2 vẫn còn được chọn
    expect(find.text('Bước 2/5'), findsOneWidget);
  });

  testWidgets('Đang ghi nhận đồng ý thì không bấm Để sau được nữa', (
    tester,
  ) async {
    await open(tester, (r) => ConsentScreen(repository: r));
    await tap(tester, 'Tôi đã đọc và đồng ý');
    server.delay = const Duration(seconds: 1);
    await tester.tap(find.text('Đồng ý và bắt đầu'));
    await tester.pump();
    final later = find.widgetWithText(TextButton, 'Để sau');
    expect(tester.widget<TextButton>(later).onPressed, isNull);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });
}
