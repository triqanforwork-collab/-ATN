import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/main.dart';
import 'package:speaking_practice_prototype/models/auth_session.dart';
import 'package:speaking_practice_prototype/screens/home_screen.dart';
import 'package:speaking_practice_prototype/screens/survey_screen.dart';

// Kiểm tra 4 tiêu chí chấp nhận của UR-27 (màn chào mừng khi đã lưu phiên).
void main() {
  MockRepository repoWith({required bool surveyCompleted}) => MockRepository(
        savedSession: AuthSession(
          displayName: 'Hà Anh Quân',
          surveyCompleted: surveyCompleted,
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
    await tester.pumpWidget(SpeakingPracticeApp(repository: MockRepository()));
    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.byType(FilledButton), findsWidgets);
    await tester.pump(const Duration(milliseconds: 1500));
  });

  test('Đăng xuất rồi đăng ký tài khoản mới thì hỏi đồng ý lại', () {
    final repo = repoWith(surveyCompleted: true);
    expect(repo.consentGiven, isTrue);
    repo
      ..clearSession()
      ..saveSession(
        const AuthSession(displayName: 'Thu', surveyCompleted: false),
      );
    expect(repo.consentGiven, isFalse);
  });
}
