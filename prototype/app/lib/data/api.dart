import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import '../models/auth_session.dart';
import '../models/scenario.dart';
import '../models/session.dart';
import '../models/user_profile.dart';
import 'api_client.dart';

export 'api_client.dart' show ApiException;

/// Client ID loại Web application trên Google Cloud, máy chủ dùng để biết mã
/// đăng nhập là cấp cho WeeSay. Đây là mã công khai, không phải khóa bí mật.
const _googleClientId =
    '220041963407-qn7padnm00lpc2ckdkcjr3abucktue35.apps.googleusercontent.com';

/// Web bắt dùng nút riêng của Google, iOS cần thêm client riêng: cả hai chưa làm.
bool get googleAvailable =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Mọi lời gọi máy chủ (SRS mục 6.3). Màn hình không gọi thẳng lớp này mà qua
/// `MockRepository`, nơi giữ phiên đăng nhập.
class Api extends ApiClient {
  Api({http.Client? client, this.googleIdToken = _googleIdToken})
    : super(client);

  /// Mở màn chọn tài khoản của Google; null là người học bấm hủy.
  final Future<String?> Function() googleIdToken;

  /// Chỉ gọi khi người học đã tích ô xác nhận tuổi.
  Future<AuthSession> register(
    String name,
    String identifier,
    String password,
  ) async => _session(
    await call('POST', '/auth/register', {
      'full_name': name,
      'identifier': identifier,
      'password': password,
      'age_confirmed': true,
    }),
  );

  Future<AuthSession> login(String identifier, String password) async =>
      _session(
        await call('POST', '/auth/login', {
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
    final body = await call('POST', '/auth/google', {'id_token': idToken});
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
        await call('POST', '/auth/google/register', {
          'id_token': idToken,
          'full_name': name,
          'age_confirmed': true,
        }),
      );

  Future<void> requestOtp(String identifier) =>
      call('POST', '/auth/otp', {'identifier': identifier});

  /// Đổi mã 6 số lấy mã đặt lại mật khẩu.
  Future<String> verifyOtp(String identifier, String code) async {
    final body = await call('POST', '/auth/otp/verify', {
      'identifier': identifier,
      'code': code,
    });
    return body['reset_token'] as String;
  }

  Future<void> resetPassword(String resetToken, String password) => call(
    'POST',
    '/auth/password',
    {'reset_token': resetToken, 'password': password},
  );

  // async/await chứ không trả thẳng _call: kiểu thật phải là Future<void> thì nơi gọi mới bắt lỗi bằng catchError được.
  Future<void> logout(String token) async {
    await call('POST', '/auth/logout', null, token);
  }

  Future<AuthSession> me(String token) async =>
      AuthSession.fromServer(token, await call('GET', '/me', null, token));

  Future<AuthSession> giveConsent(String token) async => AuthSession.fromServer(
    token,
    await call('PUT', '/me/consent', null, token),
  );

  /// Lưu khảo sát đầu vào, kể cả khi làm lại.
  Future<AuthSession> saveSurvey(String token, SurveyResult survey) async =>
      AuthSession.fromServer(
        token,
        await call('PUT', '/me/survey', survey.toJson(), token),
      );

  // --- Tình huống (backend/app/scenarios.py) ---

  Future<List<ScenarioItem>> scenarios(String token) async => [
    for (final s
        in await send(request('GET', '/scenarios', null), token) as List)
      ScenarioItem.fromJson(s as Map<String, dynamic>),
  ];

  Future<Scenario> scenario(String token, String id) async =>
      Scenario.fromJson(await call('GET', '/scenarios/$id', null, token));

  // --- Hội thoại (backend/app/conversation.py) ---

  /// Một lượt nói chờ Whisper rồi chờ lời đáp, máy chủ tự dừng sau 28 giây
  /// (NFR-03), nên chờ lâu hơn các lời gọi khác.
  static const _turnTimeout = Duration(seconds: 30);

  /// Bắt đầu phiên luyện, trả về mã phiên.
  Future<int> startSession(
    String token,
    String scenarioId,
    PracticeMode mode,
  ) async {
    final body = await call('POST', '/sessions', {
      'scenario_id': scenarioId,
      'mode': mode.name,
    }, token);
    return body['session_id'] as int;
  }

  /// Gửi bản ghi của một câu. Gửi lại cùng [turnNo] thì không bị tính hai lượt.
  Future<Turn> sendTurn(
    String token,
    int sessionId,
    int turnNo,
    Uint8List audio,
  ) async {
    final request =
        http.MultipartRequest('POST', url('/sessions/$sessionId/turns'))
          ..fields['turn_no'] = '$turnNo'
          ..files.add(
            http.MultipartFile.fromBytes(
              'audio',
              audio,
              filename: 'cau_noi.m4a',
            ),
          );
    final json = await send(request, token, _turnTimeout);
    return Turn.fromJson(json as Map<String, dynamic>);
  }

  /// Gọi lại phần AI còn thiếu của một lượt đã lưu, không phải nói lại.
  Future<Turn> retryTurn(String token, int turnId) async => Turn.fromJson(
    await call('POST', '/turns/$turnId/retry', null, token, _turnTimeout),
  );

  /// Góp ý của một lượt; null là AI còn đang chấm (mã 202, không có nội dung).
  Future<TurnFeedback?> feedback(String token, int turnId) async {
    final body = await call('GET', '/turns/$turnId/feedback', null, token);
    return body.isEmpty ? null : TurnFeedback.fromJson(body);
  }

  // --- Tổng kết và lịch sử (backend/app/summary.py) ---

  /// Kết thúc phiên, lấy tổng kết; null là phiên chưa có câu nói nào. Máy chủ
  /// chờ chấm xong các lượt cuối nên có thể lâu như một lượt nói.
  Future<SessionSummary?> endSession(String token, int sessionId) async {
    final path = '/sessions/$sessionId/end';
    final body = await call('POST', path, null, token, _turnTimeout);
    return body.isEmpty ? null : SessionSummary.fromJson(body);
  }

  /// Các phiên đã kết thúc, mới nhất trước.
  Future<List<SessionItem>> sessions(String token) async => [
    for (final s
        in await send(request('GET', '/sessions', null), token) as List)
      SessionItem.fromJson(s as Map<String, dynamic>),
  ];

  Future<SessionSummary> session(String token, int id) async =>
      SessionSummary.fromJson(await call('GET', '/sessions/$id', null, token));

  AuthSession _session(Map<String, dynamic> body) => AuthSession.fromServer(
    body['token'] as String,
    body['user'] as Map<String, dynamic>,
  );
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
