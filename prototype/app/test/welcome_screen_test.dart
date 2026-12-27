import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/main.dart';
import 'package:speaking_practice_prototype/models/auth_session.dart';
import 'package:speaking_practice_prototype/screens/home_screen.dart';
import 'package:speaking_practice_prototype/screens/profile_screen.dart';
import 'package:speaking_practice_prototype/screens/survey_screen.dart';

import 'fake_server.dart';

// Kiểm tra 4 tiêu chí chấp nhận của UR-27 (màn chào mừng khi đã lưu phiên).
void main() {
  MockRepository repoWith({required bool surveyCompleted}) =>
      FakeServer().repository(
        session: AuthSession(
          displayName: 'Hà Anh Quân',
          surveyCompleted: surveyCompleted,
          consentDate: surveyCompleted ? '2026-12-01' : null,
        ),
      );

  testWidgets('Có phiên đã lưu: hiện màn chào mừng có tên người học', (
    tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: repoWith(surveyCompleted: true)),
    );
    expect(find.text('Hà Anh Quân'), findsOneWidget);
    expect(find.text('Vào trang chủ'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsNothing);
  });

  testWidgets('Bấm "Vào trang chủ" đi tới trang chủ', (tester) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: repoWith(surveyCompleted: true)),
    );
    await tester.tap(find.text('Vào trang chủ'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Chưa làm khảo sát: nút dẫn tới khảo sát', (tester) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: repoWith(surveyCompleted: false)),
    );
    await tester.tap(find.text('Làm khảo sát đầu vào'));
    await tester.pumpAndSettle();
    expect(find.byType(SurveyScreen), findsOneWidget);
  });

  testWidgets('Đăng xuất xóa phiên và về màn đăng nhập', (tester) async {
    final repo = repoWith(surveyCompleted: true);
    await tester.pumpWidget(SpeakingPracticeApp(repository: repo));
    await tester.tap(find.text('Không phải bạn? Đăng xuất'));
    await tester.pumpAndSettle();
    expect(repo.savedSession, isNull);
    expect(find.text('Đăng nhập'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
  });

  testWidgets('Chưa có phiên: mở app vào màn đăng nhập', (tester) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: FakeServer().repository()),
    );
    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.byType(FilledButton), findsWidgets);
    await tester.pump(const Duration(milliseconds: 1500));
  });

  test('Đăng xuất rồi đăng ký tài khoản mới thì hỏi đồng ý lại', () async {
    final repo = repoWith(surveyCompleted: true);
    expect(repo.consentGiven, isTrue);
    await repo.logout();
    await repo.saveSession(
      const AuthSession(displayName: 'Thu', surveyCompleted: false),
    );
    expect(repo.consentGiven, isFalse);
  });

  testWidgets('Tài khoản vừa đăng ký: hồ sơ hiện đúng email và ngày đồng ý', (
    tester,
  ) async {
    final server = FakeServer();
    final repo = server.repository();
    // Bỏ lần nạp dở của test trước, rồi nạp ở ngoài đồng hồ giả của test.
    rootBundle.clear();
    await tester.runAsync(repo.getUserProfile);
    await tester.pumpWidget(SpeakingPracticeApp(repository: repo));
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.ensureVisible(find.text('Đăng ký'));
    await tester.tap(find.text('Đăng ký'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Minh Thu');
    await tester.enterText(fields.at(1), 'thu@example.com');
    await tester.enterText(fields.at(2), 'thu12345');
    await tester.enterText(fields.at(3), 'thu12345');
    Future<void> submit() async {
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Đăng ký'));
      await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
      await tester.pump(const Duration(milliseconds: 700));
    }

    await submit();
    expect(server.calls, isEmpty, reason: 'chưa xác nhận tuổi thì chưa gửi');
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await submit();
    expect(server.calls.single.$2['age_confirmed'], isTrue);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SurveyScreen), findsOneWidget);

    await repo.giveConsent();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfileScreen(repository: repo)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('thu@example.com'), findsOneWidget);

    await tester.tap(find.text('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Đồng ý xử lý dữ liệu'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Đã đồng ý ngày 25/12/2026'), findsOneWidget);
  });
}
