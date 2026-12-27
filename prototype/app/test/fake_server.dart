import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:speaking_practice_prototype/data/api.dart';
import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/models/auth_session.dart';
import 'package:speaking_practice_prototype/models/user_profile.dart';

/// Khảo sát mẫu cho các bài kiểm tra cần một người đã làm khảo sát.
const sampleSurvey = SurveyResult(
  level: 'B1',
  goal: 'interview',
  field: '',
  minutesPerDay: 15,
  selfWeaknesses: ['tense'],
);

/// Máy chủ giả: trả lời đúng dạng của backend/app/account.py và ghi lại các
/// lời gọi. Đặt [error] để lời gọi kế tiếp hỏng.
class FakeServer {
  final List<(String, Map<String, dynamic>, String?)> calls = [];

  /// (mã HTTP, code, message_vi); mã 0 là mất mạng.
  (int, String, String)? error;

  Map<String, dynamic> user = {
    'id': 7,
    'full_name': 'Hà Anh Quân',
    'email': 'quan@example.com',
    'phone': null,
    'settings': <String, dynamic>{},
    'consent_at': null,
    'survey_done': false,
    'level': null,
    'goal': null,
    'field': null,
    'minutes_per_day': null,
    'self_weaknesses': <String>[],
  };

  /// Cùng nội dung với CSDL vì sinh từ một nguồn (Docs/Tinh_huong_15.md).
  List<Map<String, dynamic>> scenarios = List.from(
    jsonDecode(File('assets/mock/scenarios.json').readAsStringSync()) as List,
  );

  /// Máy chủ thật không trả lời tức thì: màn hình kịp vẽ trạng thái đang chờ.
  Duration delay = Duration.zero;

  /// Thứ màn của Google trả về; null là người học bấm hủy.
  String? googleToken = 'ma-google';

  /// Tên lấy từ Google khi người này chưa có tài khoản WeeSay; null là đã có.
  String? newGoogleName;

  late final api = Api(
    client: MockClient(_answer),
    googleIdToken: () async => googleToken,
  );

  MockRepository repository({AuthSession? session}) =>
      MockRepository(savedSession: session, api: api);

  Iterable<String> get paths => calls.map((c) => c.$1);

  Future<http.Response> _answer(http.Request r) async {
    final path = r.url.path.replaceFirst('/api/v1', '');
    final body = r.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(r.body) as Map<String, dynamic>;
    calls.add((path, body, r.headers['Authorization']));
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (error case (final status, final code, final message)) {
      error = null;
      if (status == 0) throw http.ClientException('mất mạng');
      return _json(status, {'code': code, 'message_vi': message});
    }
    switch (path) {
      case '/auth/register':
        user = {...user, 'full_name': body['full_name']};
        final id = body['identifier'] as String;
        user[id.startsWith('+') ? 'phone' : 'email'] = id;
        user[id.startsWith('+') ? 'email' : 'phone'] = null;
        return _json(201, {'token': 'jwt', 'user': user});
      case '/auth/google' when newGoogleName != null:
        return _json(200, {'suggested_name': newGoogleName});
      case '/auth/google/register':
        newGoogleName = null;
        user = {...user, 'full_name': body['full_name']};
        return _json(201, {'token': 'jwt', 'user': user});
      case '/auth/login' || '/auth/google':
        return _json(200, {'token': 'jwt', 'user': user});
      case '/auth/otp':
        return _json(202, {'message_vi': 'Đã nhận.'});
      case '/auth/otp/verify':
        return body['code'] == '246810'
            ? _json(200, {'reset_token': 'ma-dat-lai'})
            : _json(422, {'code': 'otp_invalid', 'message_vi': 'Mã sai.'});
      case '/auth/password' || '/auth/logout':
        return http.Response('', 204);
      case '/me':
        return _json(200, user);
      case '/me/consent':
        user = {...user, 'consent_at': '2026-12-25T05:00:00Z'};
        return _json(200, user);
      case '/me/survey':
        user = {...user, ...body, 'survey_done': true};
        return _json(200, user);
    }
    if (path == '/scenarios') {
      return _json(200, [
        for (final s in scenarios)
          {
            for (final key in ['id', 'title_vi', 'level', 'goal']) key: s[key],
            'vocab_count': (s['target_vocab'] as List).length,
            'milestone_count': (s['milestones'] as List).length,
          },
      ]);
    }
    if (path.startsWith('/scenarios/')) {
      final id = path.split('/').last;
      final found = scenarios.where((s) => s['id'] == id).firstOrNull;
      return found == null
          ? _json(404, {'code': 'not_found', 'message_vi': 'Không tìm thấy.'})
          : _json(200, {...found}..remove('common_error_types'));
    }
    throw StateError('Máy chủ giả chưa có $path');
  }

  http.Response _json(int status, Object body) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);
}
