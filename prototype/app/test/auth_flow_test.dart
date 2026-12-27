import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:speaking_practice_prototype/data/auth_api.dart';
import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/features/authentication/screens/google_name_screen.dart';
import 'package:speaking_practice_prototype/features/authentication/screens/login_screen.dart';
import 'package:speaking_practice_prototype/main.dart';
import 'package:speaking_practice_prototype/screens/consent_screen.dart';
import 'package:speaking_practice_prototype/screens/home_screen.dart';
import 'package:speaking_practice_prototype/screens/survey_screen.dart';

import 'fake_server.dart';

// PB-25: các màn xác thực gọi máy chủ và xử lý câu trả lời ra sao.
void main() {
  late FakeServer server;
  late MockRepository repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    server = FakeServer();
    repo = server.repository();
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(SpeakingPracticeApp(repository: repo));
    await tester.pump(const Duration(milliseconds: 1500));
  }

  Future<void> tap(WidgetTester tester, Finder button) async {
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> login(WidgetTester tester) async {
    await tester.enterText(
      find.byType(TextFormField).first,
      'quan@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'mat-khau');
    await tap(tester, find.text('Đăng nhập'));
  }

  /// Tắt app rồi mở lại: bộ nhớ mất, chỉ còn thứ đã lưu trên máy.
  Future<MockRepository> reopen() async {
    final again = server.repository();
    await again.restoreSession();
    return again;
  }

  testWidgets('Đăng nhập: gửi đúng thông tin, vào khảo sát, nhớ phiên', (
    tester,
  ) async {
    await open(tester);
    await login(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(server.calls.single.$1, '/auth/login');
    expect(server.calls.single.$2, {
      'identifier': 'quan@example.com',
      'password': 'mat-khau',
    });
    expect(find.byType(SurveyScreen), findsOneWidget);

    final again = await reopen();
    expect(again.savedSession?.displayName, 'Hà Anh Quân');
    expect(server.calls.last.$1, '/me');
    expect(server.calls.last.$3, 'Bearer jwt');
  });

  testWidgets('Số điện thoại gửi lên ở dạng +84, không dấu cách, không số 0', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('auth_mode_tab_phone')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '0987654321');
    await tester.enterText(find.byType(TextFormField).last, 'mat-khau');
    await tap(tester, find.text('Đăng nhập'));
    expect(server.calls.single.$2['identifier'], '+84987654321');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });

  testWidgets('Đã làm khảo sát thì đăng nhập xong vào thẳng trang chủ', (
    tester,
  ) async {
    server.user = {...server.user, 'survey_done': true};
    await tester.runAsync(repo.getUserProfile);
    await open(tester);
    await login(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('Sai mật khẩu hoặc mất mạng: báo lỗi, ở lại màn đăng nhập', (
    tester,
  ) async {
    await open(tester);
    for (final (error, message) in [
      ((401, 'login_failed', 'Chưa đúng.'), 'Chưa đúng.'),
      (
        (0, '', ''),
        'Không kết nối được máy chủ. Bạn kiểm tra mạng rồi thử lại nhé.',
      ),
    ]) {
      server.error = error;
      await login(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(message), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(repo.savedSession, isNull);
      await tester.pump(const Duration(seconds: 2));
    }
    await tester.pumpAndSettle();
  });

  testWidgets('Google: đăng nhập được, bấm hủy thì không có gì xảy ra', (
    tester,
  ) async {
    await open(tester);
    server.googleToken = null;
    await tap(tester, find.text('Tiếp tục với Google'));
    expect(server.calls, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    server.googleToken = 'ma-google';
    await tap(tester, find.text('Tiếp tục với Google'));
    expect(server.calls.single.$2, {'id_token': 'ma-google'});
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(SurveyScreen), findsOneWidget);
  });

  /// Bấm nút Google bằng một tài khoản Google chưa dùng WeeSay bao giờ.
  Future<void> openGoogleName(WidgetTester tester) async {
    server.newGoogleName = 'Lan Trần';
    await open(tester);
    await tap(tester, find.text('Tiếp tục với Google'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(GoogleNameScreen), findsOneWidget);
  }

  testWidgets('Google lần đầu: hỏi tên, xác nhận tuổi rồi mới tạo tài khoản', (
    tester,
  ) async {
    await openGoogleName(tester);
    final name = find.byType(TextFormField);
    expect(find.text('Lan Trần'), findsOneWidget, reason: 'điền sẵn tên');

    // Chưa tích ô tuổi, hoặc xóa trống tên: báo tại ô đó, chưa gửi gì.
    await tap(tester, find.text('Tiếp tục'));
    expect(find.text('Bạn cần xác nhận để tạo tài khoản.'), findsOneWidget);
    await tap(tester, find.byType(CheckboxListTile));
    await tester.enterText(name, ' ');
    await tap(tester, find.text('Tiếp tục'));
    expect(find.text('Bạn cần xác nhận để tạo tài khoản.'), findsNothing);
    expect(find.text('Hãy nhập tên của bạn.'), findsOneWidget);
    expect(server.paths, ['/auth/google']);

    // Mất mạng thì ở lại, tên vừa gõ còn nguyên, bấm lại được.
    await tester.enterText(name, ' Lan ');
    server.error = (0, '', '');
    await tap(tester, find.text('Tiếp tục'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(repo.savedSession, isNull);
    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, find.text('Tiếp tục'));
    expect(server.calls.last.$1, '/auth/google/register');
    expect(server.calls.last.$2, {
      'id_token': 'ma-google',
      'full_name': 'Lan',
      'age_confirmed': true,
    });
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(SurveyScreen), findsOneWidget);
    expect(repo.savedSession!.displayName, 'Lan');
  });

  testWidgets('Google lần đầu: hủy thì về đăng nhập, không tạo tài khoản', (
    tester,
  ) async {
    await openGoogleName(tester);
    await tap(tester, find.text('Hủy đăng ký'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(server.paths, ['/auth/google']);
    expect(repo.savedSession, isNull);
    // Đổi ý thì bấm lại nút Google được ngay.
    await tap(tester, find.text('Tiếp tục với Google'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(GoogleNameScreen), findsOneWidget);
  });

  testWidgets(
    'Google lần đầu: để quá lâu, mã của Google hết hạn thì quay lại',
    (tester) async {
      await openGoogleName(tester);
      await tap(tester, find.byType(CheckboxListTile));
      server.error = (401, 'google_failed', 'Google chưa xác nhận được.');
      await tap(tester, find.text('Tiếp tục'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Google chưa xác nhận được.'), findsOneWidget);
    },
  );

  // Ba câu mô tả đầu lấy từ log thật trên Pixel 7 ngày 27/12/2026. Thư viện gộp
  // cả lỗi mạng và lỗi khai báo SHA-1 vào "canceled".
  test('Google: chỉ im lặng khi người học tự bấm hủy', () {
    String? codeOf(GoogleSignInExceptionCode code, String? description) =>
        googleError(
          GoogleSignInException(code: code, description: description),
        )?.code;
    const canceled = GoogleSignInExceptionCode.canceled;
    const unknown = GoogleSignInExceptionCode.unknownError;

    expect(codeOf(canceled, '[16] Cancelled by user.'), isNull);
    expect(
      codeOf(canceled, '[16] error communicating with server'),
      'google_failed',
    );
    expect(
      codeOf(unknown, 'No credential available: No credentials available'),
      'google_no_account',
    );
    expect(codeOf(canceled, '[16] Account reauth failed.'), 'google_failed');
    expect(codeOf(canceled, 'activity is cancelled by the user.'), isNull);
    expect(codeOf(canceled, null), isNull);
    expect(codeOf(unknown, null), 'google_failed');
  });

  testWidgets('iOS chưa có đăng nhập Google thì không hiện nút', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await open(tester);
    expect(find.text('Tiếp tục với Google'), findsNothing);
    expect(find.text('hoặc'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'Gửi lại mã chỉ bấm được sau 60 giây, đặt lại bằng mã máy chủ cấp',
    (tester) async {
      await open(tester);
      await tester.enterText(
        find.byType(TextFormField).first,
        'quan@example.com',
      );
      await tap(tester, find.text('Quên mật khẩu?'));
      await tester.pumpAndSettle();
      server.error = (503, 'otp_unavailable', 'Chưa gửi được mã.');
      await tap(tester, find.text('Gửi mã'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Chưa gửi được mã.'), findsOneWidget);
      expect(find.text('Nhập mã 6 số'), findsNothing);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();

      await tap(tester, find.text('Gửi mã'));
      await tester.pump(const Duration(milliseconds: 500));
      final early = find.textContaining('Gửi lại mã sau');
      expect(early, findsOneWidget);
      await tap(tester, early);
      expect(server.calls, hasLength(2));
      await tester.pump(const Duration(seconds: 60));
      server.delay = const Duration(milliseconds: 50);
      await tap(tester, find.text('Gửi lại mã'));
      expect(server.calls, hasLength(3));
      await tester.pump(const Duration(milliseconds: 100));
      final otp = find.byKey(const ValueKey('otp_input_field'));
      bool focused() => tester.widget<TextField>(otp).focusNode!.hasFocus;
      expect(focused(), isTrue, reason: 'gửi lại mã xong thì gõ được ngay');
      await tester.enterText(otp, '111111');
      await tap(tester, find.text('Xác minh mã'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Mã sai.'), findsOneWidget);
      expect(focused(), isTrue, reason: 'nhập sai thì gõ lại được ngay');

      await tester.enterText(
        find.byKey(const ValueKey('otp_input_field')),
        '246810',
      );
      await tap(tester, find.text('Xác minh mã'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), 'moi12345');
      await tester.enterText(find.byType(TextFormField).at(1), 'moi12345');
      await tester.pump(const Duration(seconds: 5)); // thông báo gửi mã tắt đi
      await tester.pumpAndSettle();
      await tap(tester, find.text('Đặt lại mật khẩu'));
      expect(server.calls.last.$1, '/auth/password');
      expect(server.calls.last.$2, {
        'reset_token': 'ma-dat-lai',
        'password': 'moi12345',
      });
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );

  test('Mở lại app: máy chủ từ chối thì xóa phiên, mất mạng thì giữ', () async {
    await repo.saveSession(await server.api.login('a', 'b'));
    server.error = (0, '', '');
    expect((await reopen()).savedSession, isNotNull);
    server.error = (503, 'db_unavailable', 'CSDL tắt.');
    expect((await reopen()).savedSession, isNotNull);
    server.error = (401, 'unauthorized', 'Bạn cần đăng nhập.');
    expect((await reopen()).savedSession, isNull);
    server.calls.clear();
    expect((await reopen()).savedSession, isNull);
    expect(server.calls, isEmpty, reason: 'phiên phải bị xóa khỏi máy');
  });

  test('Đăng xuất: báo máy chủ, mất mạng vẫn xóa phiên trên máy', () async {
    for (final error in [null, (0, '', '')]) {
      await repo.saveSession(await server.api.login('a', 'b'));
      server.error = error;
      await repo.logout();
      await pumpEventQueue();
      expect(server.calls.last.$1, '/auth/logout');
      expect(server.calls.last.$3, 'Bearer jwt');
      expect(repo.savedSession, isNull);
      expect((await reopen()).savedSession, isNull);
    }
  });

  test('Đăng nhập lại trên máy đã làm khảo sát thì không hỏi lại', () async {
    await repo.saveSession(await server.api.login('a', 'b'));
    await repo.markSurveyCompleted();
    await repo.logout();
    await repo.saveSession(await server.api.login('a', 'b'));
    expect(repo.savedSession!.surveyCompleted, isTrue);
    server.user = {...server.user, 'id': 8};
    await repo.saveSession(await server.api.login('c', 'd'));
    expect(repo.savedSession!.surveyCompleted, isFalse, reason: 'người khác');
  });

  testWidgets('Đồng ý dữ liệu: máy chủ chưa ghi nhận thì chưa tính là đồng ý', (
    tester,
  ) async {
    await repo.saveSession(await server.api.login('a', 'b'));
    await tester.pumpWidget(MaterialApp(home: ConsentScreen(repository: repo)));
    await tester.scrollUntilVisible(find.byType(CheckboxListTile), 200);
    await tap(tester, find.byType(CheckboxListTile));
    server.error = (0, '', '');
    await tap(tester, find.text('Đồng ý và bắt đầu'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(repo.consentGiven, isFalse);
    await tap(tester, find.text('Đồng ý và bắt đầu'));
    await tester.pumpAndSettle();
    expect(repo.consentGiven, isTrue);
    expect(repo.savedSession!.consentDate, '2026-12-25');
  });
}
