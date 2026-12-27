import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:speaking_practice_prototype/features/authentication/animations/mascot_animation.dart';
import 'package:speaking_practice_prototype/features/authentication/widgets/mascot_widget.dart';
import 'package:speaking_practice_prototype/main.dart';

import 'fake_server.dart';

void main() {
  testWidgets('WeeSay app starts at LoginScreen', (WidgetTester tester) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: FakeServer().repository()),
    );

    expect(find.text('WeeSay'), findsOneWidget);
    expect(find.text('Mừng bạn quay lại!'), findsOneWidget);
    expect(find.text('Tiếp tục hành trình tiếng Anh của bạn.'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.text('Tiếp tục với Google'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1500));
  });

  testWidgets('Mascot tracks focus and peeks when password is shown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: FakeServer().repository()),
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
      SpeakingPracticeApp(repository: FakeServer().repository()),
    );

    await tester.enterText(find.byType(TextFormField).first, 'invalid');
    await tester.ensureVisible(find.text('Đăng nhập'));
    await tester.tap(find.text('Đăng nhập'));
    await tester.pump();

    expect(find.text('Email chưa đúng định dạng.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1500));
  });

  testWidgets(
    'Navigates from Login to Register and validates confirm password',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        SpeakingPracticeApp(repository: FakeServer().repository()),
      );
      await tester.pump(const Duration(milliseconds: 1500));

      await tester.ensureVisible(find.text('Đăng ký'));
      await tester.tap(find.text('Đăng ký'));
      await tester.pumpAndSettle();

      expect(find.text('Tạo tài khoản'), findsOneWidget);
      expect(
        find.text('Bắt đầu hành trình tiếng Anh của bạn.'),
        findsOneWidget,
      );
      expect(find.byType(TextFormField), findsNWidgets(4));

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Ha Anh Quan');
      await tester.enterText(fields.at(1), 'quan@gmail.com');
      await tester.enterText(fields.at(2), '123456');
      await tester.enterText(fields.at(3), '654321');

      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Đăng ký'));
      await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
      await tester.pump();

      expect(find.text('Mật khẩu nhập lại không khớp.'), findsOneWidget);
      expect(find.text('Bạn cần xác nhận để tạo tài khoản.'), findsOneWidget);

      await tester.ensureVisible(find.text('Đăng nhập'));
      await tester.tap(find.text('Đăng nhập'));
      await tester.pumpAndSettle();

      expect(find.text('Mừng bạn quay lại!'), findsOneWidget);
    },
  );

  testWidgets(
    'ForgotPassword sends 6-digit OTP with 180s timer, rejects wrong code, and resets password',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        SpeakingPracticeApp(repository: FakeServer().repository()),
      );
      await tester.pump(const Duration(milliseconds: 1500));

      await tester.ensureVisible(find.text('Quên mật khẩu?'));
      await tester.tap(find.text('Quên mật khẩu?'));
      await tester.pumpAndSettle();

      expect(find.text('Quên mật khẩu?'), findsOneWidget);
      expect(find.text('Gửi mã'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'quan.ha@example.com',
      );
      await tester.ensureVisible(find.text('Gửi mã'));
      await tester.tap(find.text('Gửi mã'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Nhập mã 6 số'), findsOneWidget);
      expect(find.text('03:00 (180 giây)'), findsOneWidget);
      for (int i = 0; i < 6; i++) {
        expect(find.byKey(ValueKey('otp_box_$i')), findsOneWidget);
      }

      // Đếm ngược sau 1 giây -> 02:59 (179s).
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('02:59 (179 giây)'), findsOneWidget);

      // Nhập sai mã -> báo lỗi và bắt nhập lại.
      final otpField = find.byKey(const ValueKey('otp_input_field'));
      await tester.enterText(otpField, '999999');
      await tester.ensureVisible(find.text('Xác minh mã'));
      await tester.tap(find.text('Xác minh mã'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Mã sai.'), findsOneWidget);

      // Nhập đúng mã -> sang màn Đổi mật khẩu.
      await tester.enterText(otpField, '246810');
      await tester.ensureVisible(find.text('Xác minh mã'));
      await tester.tap(find.text('Xác minh mã'));
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(find.text('Tạo mật khẩu mới'), findsOneWidget);
      expect(find.text('Đặt lại mật khẩu'), findsOneWidget);

      // Nhập mật khẩu mới khớp nhau -> quay lại LoginScreen.
      final pwFields = find.byType(TextFormField);
      await tester.enterText(pwFields.at(0), 'newpass123');
      await tester.enterText(pwFields.at(1), 'newpass123');
      await tester.ensureVisible(find.text('Đặt lại mật khẩu'));
      await tester.tap(find.text('Đặt lại mật khẩu'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(find.text('Mừng bạn quay lại!'), findsOneWidget);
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
      SpeakingPracticeApp(repository: FakeServer().repository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.text('Mừng bạn quay lại!'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Chuyển sang tab Phone trên màn hình nhỏ 320x568 vẫn không tràn giao diện.
    await tester.tap(find.byKey(const ValueKey('auth_mode_tab_phone')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('identity_field_phone')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Login switches Email/Phone tabs, validates phone, and logs in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: FakeServer().repository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    await tester.tap(find.byKey(const ValueKey('auth_mode_tab_phone')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('identity_field_phone')), findsOneWidget);
    expect(find.byKey(const ValueKey('identity_field_email')), findsNothing);

    // Nhập SĐT ngắn không hợp lệ -> hiện thông báo lỗi.
    await tester.enterText(
      find.byKey(const ValueKey('identity_field_phone')),
      '12345',
    );
    await tester.ensureVisible(find.text('Đăng nhập'));
    await tester.tap(find.text('Đăng nhập'));
    await tester.pump();
    expect(find.text('Số điện thoại cần có 9–11 chữ số.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));

    // Chuyển lại Email -> hiện lại ô Email; sau đó quay lại Phone và đăng nhập thành công.
    await tester.tap(find.byKey(const ValueKey('auth_mode_tab_email')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('identity_field_email')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('auth_mode_tab_phone')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('identity_field_phone')),
      '0987654321',
    );
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.ensureVisible(find.text('Đăng nhập'));
    await tester.tap(find.text('Đăng nhập'));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('Mừng bạn quay lại!'), findsNothing);
  });

  testWidgets('Register supports Phone tab switching and phone validation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: FakeServer().repository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    await tester.ensureVisible(find.text('Đăng ký'));
    await tester.tap(find.text('Đăng ký'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('auth_mode_tab_phone')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('identity_field_phone')), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ha Anh Quan');
    await tester.enterText(fields.at(1), '123');
    await tester.enterText(fields.at(2), '123456');
    await tester.enterText(fields.at(3), '123456');

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.pump();

    expect(find.text('Số điện thoại cần có 9–11 chữ số.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));
  });

  testWidgets('ForgotPassword recovers via SMS OTP from Phone tab', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: FakeServer().repository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    await tester.tap(find.byKey(const ValueKey('auth_mode_tab_phone')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('identity_field_phone')),
      '0987654321',
    );

    await tester.ensureVisible(find.text('Quên mật khẩu?'));
    await tester.tap(find.text('Quên mật khẩu?'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('identity_field_phone')), findsOneWidget);
    expect(
      find.text('Nhập số điện thoại, WeeSay sẽ gửi mã SMS 6 số.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Gửi mã'));
    await tester.tap(find.text('Gửi mã'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.textContaining('Nếu +84 987654321 đã có tài khoản'),
      findsOneWidget,
    );
    expect(find.textContaining('Spam'), findsNothing);
    expect(find.text('Đổi số điện thoại'), findsOneWidget);
    expect(find.text('03:00 (180 giây)'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('otp_input_field')),
      '246810',
    );
    await tester.ensureVisible(find.text('Xác minh mã'));
    await tester.tap(find.text('Xác minh mã'));
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.text('Đặt mật khẩu mới cho +84 987654321'), findsOneWidget);

    final pwFields = find.byType(TextFormField);
    await tester.enterText(pwFields.at(0), 'newpass123');
    await tester.enterText(pwFields.at(1), 'newpass123');
    await tester.ensureVisible(find.text('Đặt lại mật khẩu'));
    await tester.tap(find.text('Đặt lại mật khẩu'));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('Mừng bạn quay lại!'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
  });
}
