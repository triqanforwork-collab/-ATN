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

/// Một lượt nói đã xử lý xong, đúng dạng của `POST /sessions/{id}/turns`.
Map<String, dynamic> sampleTurn(int id, String said, String reply) => {
  'turn_id': id,
  'turn_no': id,
  'transcript': said,
  'ai_reply': reply,
};

/// Góp ý đúng dạng của `GET /turns/{id}/feedback`.
Map<String, dynamic> sampleFeedback({
  bool ok = true,
  List<Map<String, String>> errors = const [],
  String relevance = 'relevant',
  List<String> used = const [],
  List<String> unused = const [],
  Map<String, int>? fluency = const {'words_per_minute': 110, 'long_pauses': 0},
  List<String> milestones = const [],
}) => {
  'status': ok ? 'green' : 'yellow',
  'praise_vi': 'Bạn nói rõ ý.',
  'corrected': '',
  'errors': errors,
  'relevance': {'label': relevance, 'reason_vi': 'Trả lời đúng câu hỏi.'},
  'vocab': {'used': used, 'unused': unused},
  'fluency': fluency,
  'milestones_reached': milestones,
};

/// Một phiên đã kết thúc, đúng dạng của `GET /sessions/{id}`.
Map<String, dynamic> sampleSummary({
  int id = 31,
  String mode = 'practice',
  required Map<String, dynamic> scenario,
  Map<String, int?> scores = const {
    'overall': 72,
    'grammar': 81,
    'relevance': 63,
    'vocab': 60,
    'fluency': 85,
  },
  List<Map<String, Object>> topErrors = const [],
  List<String> milestones = const [],
  List<Map<String, String>> retries = const [],
  List<Map<String, dynamic>> turns = const [],
}) => {
  'session_id': id,
  'mode': mode,
  'ended_at': '2026-12-27T05:00:00Z',
  'scenario': scenario,
  'scores': scores,
  'top_errors': topErrors,
  'milestones_completed': milestones,
  'sentences_to_retry': retries,
  'turns': turns,
};

/// Máy chủ giả: trả lời đúng dạng của máy chủ thật (backend/app/) và ghi lại các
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

  /// Câu trả lời sắp tới cho mỗi lần gửi câu nói hoặc gửi lại. Mỗi phần tử là
  /// một lượt, hoặc (mã HTTP, code) khi hỏng.
  final List<Object> turns = [];

  /// Góp ý theo mã lượt: null là đang chấm, không có trong bảng là không chấm
  /// được.
  final Map<int, Map<String, dynamic>?> feedback = {};

  /// Các phiên đã kết thúc, mới nhất trước ([sampleSummary]). Kết thúc phiên
  /// không có trong bảng này là phiên chưa có câu nói nào.
  final List<Map<String, dynamic>> ended = [];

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
    final body = switch (r.headers['content-type']) {
      _ when r.bodyBytes.isEmpty => <String, dynamic>{},
      // Bản ghi âm gửi dạng multipart: chỉ cần đọc số thứ tự lượt.
      final type? when type.startsWith('multipart') => <String, dynamic>{
        'turn_no': RegExp(
          r'name="turn_no"\s+(\d+)',
        ).firstMatch(latin1.decode(r.bodyBytes))![1],
      },
      _ => jsonDecode(r.body) as Map<String, dynamic>,
    };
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
    if (path == '/sessions') {
      if (r.method == 'POST') return _json(201, {'session_id': 31});
      return _json(200, [
        for (final s in ended)
          {
            for (final key in ['session_id', 'mode', 'ended_at']) key: s[key],
            'title_vi': (s['scenario'] as Map)['title_vi'],
            'score': (s['scores'] as Map)['overall'],
          },
      ]);
    }
    if (path.endsWith('/turns') || path.endsWith('/retry')) {
      switch (turns.removeAt(0)) {
        case (final int status, final String code):
          final saved = code == 'llm_unavailable';
          return _json(status, {
            'code': code,
            'message_vi': 'Lỗi $code.',
            if (saved) 'turn_id': 1,
            if (saved) 'transcript': 'I want table for two.',
          });
        case final turn:
          return _json(201, turn);
      }
    }
    if (path.endsWith('/feedback')) {
      final id = int.parse(path.split('/')[2]);
      if (!feedback.containsKey(id)) {
        return _json(503, {
          'code': 'llm_unavailable',
          'message_vi': 'Chưa chấm được.',
        });
      }
      final f = feedback[id];
      return f == null ? http.Response('', 202) : _json(200, f);
    }
    if (RegExp(r'^/sessions/(\d+)(/end)?$').firstMatch(path) case final m?) {
      final found = ended
          .where((s) => '${s['session_id']}' == m[1])
          .firstOrNull;
      return found == null ? http.Response('', 204) : _json(200, found);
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
