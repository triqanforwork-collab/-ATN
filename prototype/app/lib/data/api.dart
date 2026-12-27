import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../models/auth_session.dart';
import '../models/scenario.dart';
import '../models/user_profile.dart';

/// Địa chỉ máy chủ. Máy chủ thật: thêm `--dart-define=API_URL=https://...` khi build.
/// Máy ảo Android gọi máy tính đang chạy nó bằng địa chỉ 10.0.2.2.
final String _defaultServer = const String.fromEnvironment('API_URL') != ''
    ? const String.fromEnvironment('API_URL')
    : !kIsWeb && defaultTargetPlatform == TargetPlatform.android
    ? 'http://10.0.2.2:8000'
    : 'http://127.0.0.1:8000';

/// Client ID loại Web application trên Google Cloud, máy chủ dùng để biết mã
/// đăng nhập là cấp cho WeeSay. Đây là mã công khai, không phải khóa bí mật.
const _googleClientId =
    '220041963407-qn7padnm00lpc2ckdkcjr3abucktue35.apps.googleusercontent.com';

/// Web bắt dùng nút riêng của Google, iOS cần thêm client riêng: cả hai chưa làm.
bool get googleAvailable =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Lỗi máy chủ báo về; [message] là câu tiếng Việt hiện được cho người học.
class ApiException implements Exception {
  /// Mã HTTP; 0 là không tới được máy chủ.
  final int status;
  final String code;
  final String message;

  const ApiException(this.status, this.code, this.message);

  @override
  String toString() => 'ApiException($status, $code)';
}

/// Mọi lời gọi máy chủ (SRS mục 6.3). Màn hình không gọi thẳng lớp này mà qua
/// `MockRepository`, nơi giữ phiên đăng nhập.
class Api {
  Api({http.Client? client, this.googleIdToken = _googleIdToken})
    : _client = client ?? http.Client();

  final http.Client _client;

  /// Mở màn chọn tài khoản của Google; null là người học bấm hủy.
  final Future<String?> Function() googleIdToken;

  /// Chỉ gọi khi người học đã tích ô xác nhận tuổi.
  Future<AuthSession> register(
    String name,
    String identifier,
    String password,
  ) async => _session(
    await _call('POST', '/auth/register', {
      'full_name': name,
      'identifier': identifier,
      'password': password,
      'age_confirmed': true,
    }),
  );

  Future<AuthSession> login(String identifier, String password) async =>
      _session(
        await _call('POST', '/auth/login', {
          'identifier': identifier,
          'password': password,
        }),
      );

  /// null là người học bấm hủy ở màn của Google. `session` null là chưa có tài
  /// khoản: máy chủ chưa lưu gì, hỏi tên rồi gọi [registerWithGoogle].
  Future<({String idToken, AuthSession? session, String suggestedName})?>
  loginWithGoogle() async {
    final idToken = await googleIdToken();
    if (idToken == null) return null;
    final body = await _call('POST', '/auth/google', {'id_token': idToken});
    return (
      idToken: idToken,
      session: body.containsKey('token') ? _session(body) : null,
      suggestedName: body['suggested_name'] as String? ?? '',
    );
  }

  /// Tạo tài khoản cho người dùng Google. Chỉ gọi khi người học đã tích ô xác
  /// nhận tuổi.
  Future<AuthSession> registerWithGoogle(String idToken, String name) async =>
      _session(
        await _call('POST', '/auth/google/register', {
          'id_token': idToken,
          'full_name': name,
          'age_confirmed': true,
        }),
      );

  Future<void> requestOtp(String identifier) =>
      _call('POST', '/auth/otp', {'identifier': identifier});

  /// Đổi mã 6 số lấy mã đặt lại mật khẩu.
  Future<String> verifyOtp(String identifier, String code) async {
    final body = await _call('POST', '/auth/otp/verify', {
      'identifier': identifier,
      'code': code,
    });
    return body['reset_token'] as String;
  }

  Future<void> resetPassword(String resetToken, String password) => _call(
    'POST',
    '/auth/password',
    {'reset_token': resetToken, 'password': password},
  );

  // async/await chứ không trả thẳng _call: kiểu thật phải là Future<void> thì nơi gọi mới bắt lỗi bằng catchError được.
  Future<void> logout(String token) async {
    await _call('POST', '/auth/logout', null, token);
  }

  Future<AuthSession> me(String token) async =>
      AuthSession.fromServer(token, await _call('GET', '/me', null, token));

  Future<AuthSession> giveConsent(String token) async => AuthSession.fromServer(
    token,
    await _call('PUT', '/me/consent', null, token),
  );

  /// Lưu khảo sát đầu vào, kể cả khi làm lại.
  Future<AuthSession> saveSurvey(String token, SurveyResult survey) async =>
      AuthSession.fromServer(
        token,
        await _call('PUT', '/me/survey', survey.toJson(), token),
      );

  // --- Tình huống (backend/app/scenarios.py) ---

  Future<List<ScenarioItem>> scenarios(String token) async => [
    for (final s in await _send('GET', '/scenarios', null, token) as List)
      ScenarioItem.fromJson(s as Map<String, dynamic>),
  ];

  Future<Scenario> scenario(String token, String id) async =>
      Scenario.fromJson(await _call('GET', '/scenarios/$id', null, token));

  AuthSession _session(Map<String, dynamic> body) => AuthSession.fromServer(
    body['token'] as String,
    body['user'] as Map<String, dynamic>,
  );

  /// Lời gọi trả về một đối tượng JSON; không có nội dung thì trả {}.
  Future<Map<String, dynamic>> _call(
    String method,
    String path,
    Map<String, dynamic>? body, [
    String? token,
  ]) async =>
      await _send(method, path, body, token) as Map<String, dynamic>? ?? {};

  /// Gửi một lời gọi, trả về JSON đã giải mã, null khi không có nội dung.
  /// Mọi lỗi đều thành [ApiException].
  Future<Object?> _send(
    String method,
    String path,
    Map<String, dynamic>? body, [
    String? token,
  ]) async {
    final request =
        http.Request(method, Uri.parse('$_defaultServer/api/v1$path'))
          ..headers['Content-Type'] = 'application/json'
          ..body = body == null ? '' : jsonEncode(body);
    if (token != null) request.headers['Authorization'] = 'Bearer $token';

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request),
      ).timeout(const Duration(seconds: 15));
    } on Exception {
      throw const ApiException(
        0,
        'offline',
        'Không kết nối được máy chủ. Bạn kiểm tra mạng rồi thử lại nhé.',
      );
    }
    Object? json;
    try {
      if (response.bodyBytes.isNotEmpty) {
        json = jsonDecode(utf8.decode(response.bodyBytes));
      }
    } on FormatException {
      json = null; // máy chủ trung gian trả trang HTML chẳng hạn
    }
    if (response.statusCode >= 400) {
      final error = json is Map ? json : const {};
      throw ApiException(
        response.statusCode,
        error['code'] as String? ?? 'unknown',
        error['message_vi'] as String? ?? 'Máy chủ gặp lỗi. Bạn thử lại sau.',
      );
    }
    return json;
  }
}

Future<void>? _googleReady;

const _googleFailed = ApiException(
  0,
  'google_failed',
  'Chưa đăng nhập bằng Google được. Bạn thử lại, hoặc dùng email hay số '
      'điện thoại.',
);

/// Lỗi cần báo cho người học, null khi họ tự bấm hủy.
@visibleForTesting
ApiException? googleError(GoogleSignInException e) {
  final reason = e.description ?? '';
  // Thư viện gộp cả lỗi mạng và lỗi khai báo SHA-1 vào "canceled", nên phải đọc
  // thêm câu mô tả: tự hủy thì có chữ "Cancelled".
  if (e.code == GoogleSignInExceptionCode.canceled &&
      (reason.isEmpty || reason.toLowerCase().contains('cancel'))) {
    return null;
  }
  // Thư viện không có mã riêng cho trường hợp này, chỉ có câu mô tả.
  if (reason.contains('No credential')) {
    return const ApiException(
      0,
      'google_no_account',
      'Máy chưa có tài khoản Google, hoặc dịch vụ Google trên máy quá cũ. '
          'Bạn thêm tài khoản trong Cài đặt của máy rồi thử lại, hoặc dùng '
          'email hay số điện thoại.',
    );
  }
  return _googleFailed;
}

Future<String?> _googleIdToken() async {
  try {
    await (_googleReady ??= GoogleSignIn.instance.initialize(
      serverClientId: _googleClientId,
    ));
    final account = await GoogleSignIn.instance.authenticate();
    return account.authentication.idToken ?? (throw _googleFailed);
  } on GoogleSignInException catch (e) {
    debugPrint('Google: ${e.code.name} ${e.description}');
    final error = googleError(e);
    if (error == null) return null;
    throw error;
  }
}
