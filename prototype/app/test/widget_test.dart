import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/features/authentication/animations/mascot_animation.dart';
import 'package:speaking_practice_prototype/features/authentication/widgets/mascot_widget.dart';
import 'package:speaking_practice_prototype/main.dart';

void main() {
  testWidgets('WeeSay app starts at LoginScreen', (WidgetTester tester) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );

    expect(find.text('WeeSay'), findsOneWidget);
    expect(find.text('Welcome back!'), findsOneWidget);
    expect(find.text('Continue your English journey.'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1500));
  });

  testWidgets('Mascot tracks focus and peeks when password is shown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    await tester.tap(find.byType(TextFormField).first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<WeeSayMascotHead>(find.byType(WeeSayMascotHead)).expression,
      MascotExpression.looking,
    );

    await tester.tap(find.byType(TextFormField).last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<WeeSayMascotHead>(find.byType(WeeSayMascotHead)).expression,
      MascotExpression.password,
    );

    await tester.tap(find.byIcon(Icons.visibility_off_outlined));
    await tester.pumpAndSettle();
    expect(
      tester.widget<WeeSayMascotHead>(find.byType(WeeSayMascotHead)).expression,
      MascotExpression.peeking,
    );
  });

  testWidgets('Invalid email shows validation message', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );

    await tester.enterText(find.byType(TextFormField).first, 'invalid');
    await tester.tap(find.text('Log In'));
    await tester.pump();

    expect(
      find.text('That does not look like a valid email.'),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 1500));
  });

  testWidgets('Navigates from Login to Register and validates confirm password', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    await tester.ensureVisible(find.text('Register'));
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Start your English journey.'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(4));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ha Anh Quan');
    await tester.enterText(fields.at(1), 'quan@gmail.com');
    await tester.enterText(fields.at(2), '123456');
    await tester.enterText(fields.at(3), '654321');

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Register'));
    await tester.tap(find.widgetWithText(FilledButton, 'Register'));
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsOneWidget);

    await tester.ensureVisible(find.text('Log In'));
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back!'), findsOneWidget);
  });

  testWidgets(
    'ForgotPassword sends 6-digit OTP with 180s timer, rejects wrong code, and resets password',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        SpeakingPracticeApp(repository: MockRepository()),
      );
      await tester.pump(const Duration(milliseconds: 1500));

      await tester.ensureVisible(find.text('Forgot password?'));
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();

      expect(find.text('Forgot password?'), findsOneWidget);
      expect(find.text('Send code'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'quan.ha@example.com',
      );
      await tester.ensureVisible(find.text('Send code'));
      await tester.tap(find.text('Send code'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(find.text('Enter 6-digit code'), findsOneWidget);
      expect(find.text('03:00 (180s)'), findsOneWidget);
      for (int i = 0; i < 6; i++) {
        expect(find.byKey(ValueKey('otp_box_$i')), findsOneWidget);
      }

      // Đếm ngược sau 1 giây -> 02:59 (179s).
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('02:59 (179s)'), findsOneWidget);

      // Nhập sai mã -> báo lỗi và bắt nhập lại.
      final otpField = find.byKey(const ValueKey('otp_input_field'));
      await tester.enterText(otpField, '999999');
      await tester.ensureVisible(find.text('Verify code'));
      await tester.tap(find.text('Verify code'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Incorrect code. Please enter it again.'),
        findsOneWidget,
      );

      // Nhập đúng mã mẫu 123456 -> sang màn Đổi mật khẩu.
      await tester.enterText(otpField, '123456');
      await tester.ensureVisible(find.text('Verify code'));
      await tester.tap(find.text('Verify code'));
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(find.text('Create new password'), findsOneWidget);
      expect(find.text('Reset password'), findsOneWidget);

      // Nhập mật khẩu mới khớp nhau -> quay lại LoginScreen.
      final pwFields = find.byType(TextFormField);
      await tester.enterText(pwFields.at(0), 'newpass123');
      await tester.enterText(pwFields.at(1), 'newpass123');
      await tester.ensureVisible(find.text('Reset password'));
      await tester.tap(find.text('Reset password'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(find.text('Welcome back!'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
    },
  );

  testWidgets('LoginScreen renders without overflow on compact 320x568 screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.text('Welcome back!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
