import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:speaking_practice_prototype/admin/admin_api.dart';
import 'package:speaking_practice_prototype/main_admin.dart';

/// Máy chủ giả của web quản trị: ghi lại các lời gọi, trả lời theo [answers].
class FakeAdminServer {
  /// Các lời gọi đã nhận: ('GET /admin/scenarios', nội dung gửi lên).
  final calls = <(String, Map<String, dynamic>)>[];

  /// Câu trả lời theo 'PHƯƠNG THỨC đường dẫn' (không kèm tham số); là hàm thì
  /// gọi với các tham số trên đường dẫn, là chuỗi thì trả nguyên văn. Không có
  /// trong bảng thì trả 204.
  late final answers = <String, Object?>{
    'POST /admin/login': {
      'token': 'jwt-quan-tri',
      'admin': {'id': 1, 'full_name': 'Quản Trị', 'email': 'qt@example.com'},
    },
    'GET /admin/overview': overview,
    'GET /admin/scenarios': {'items': scenarios, 'total': scenarios.length},
    'GET /admin/sessions': (Map<String, String> q) => paged([
      for (final s in sessions)
        if (q['flagged'] != 'true' || s['flagged'] != 0) s,
    ], q),
    'GET /admin/sessions/30': {...sessions.first, 'turns': turns},
    'GET /admin/llm/stats': {'items': stats},
    'GET /admin/llm/calls': (Map<String, String> q) => paged(calls30Days, q),
    'GET /admin/llm/calls.csv': csv,
    'GET /admin/prompts': {'items': prompts},
    'GET /admin/users': (Map<String, String> q) => paged(users, q),
  };

  /// (mã HTTP, code, message_vi) cho lời gọi kế tiếp; mã 0 là mất mạng.
  (int, String, String)? error;

  /// Thời gian máy chủ xử lý mỗi lời gọi.
  Duration delay = Duration.zero;

  final scenarios = [
    for (final s
        in (jsonDecode(File('assets/mock/scenarios.json').readAsStringSync())
                as List)
            .cast<Map<String, dynamic>>())
      {...s, 'status': 'visible', 'sessions': 3},
  ];

  final overview = <String, Object?>{
    'users': {'total': 1032, 'active': 1030},
    'sessions': {'total': 41, 'last_7_days': 15},
    'visible_scenarios': 12,
    'ai_cost_usd': 0.0929,
    'sessions_by_day': [
      for (var i = 0; i < 14; i++)
        {'date': '2026-12-${14 + i}', 'count': i == 12 ? 0 : i + 1},
    ],
    'modes': {'practice': 26, 'simulation': 15},
    'errors': [
      {'type': 'article', 'count': 30},
      {'type': 'preposition', 'count': 10},
    ],
    'flagged': [
      {
        'session_id': 30,
        'user_name': 'Người học 30',
        'scenario_title_vi': 'Gọi món ở nhà hàng',
        'turns': 2,
      },
    ],
  };

  /// 45 người học, đủ ba cách đăng nhập; người thứ 2 bị khóa, người thứ 3 chưa
  /// làm khảo sát.
  final users = [
    for (var i = 1; i <= 45; i++)
      {
        'id': i,
        'full_name': 'Người học $i',
        'contact': i % 3 == 0 ? '+8490000000$i' : 'hoc$i@example.com',
        'provider': const ['phone', 'email', 'google'][i % 3],
        'level': i == 3 ? null : 'B1',
        'goal': i == 3 ? null : 'travel',
        'sessions': i,
        'last_active_at': '2026-12-27T05:00:00+00:00',
        'is_locked': i == 2,
      },
  ];

  /// 30 phiên, mã giảm dần. Phiên 30 có điểm và 2 lượt, phiên 29 chưa kết thúc.
  final sessions = [
    for (var id = 30; id > 0; id--)
      {
        'id': id,
        'started_at': '2026-12-27T05:00:00+00:00',
        'user_name': 'Người học $id',
        'scenario_title_vi': 'Gọi món ở nhà hàng',
        'mode': id.isEven ? 'practice' : 'simulation',
        'turns': 2,
        'score': id == 29 ? null : 75,
        'models': id == 28
            ? ['gemini-3.5-flash-lite', 'mo-hinh-la']
            : ['gemini-3.5-flash-lite'],
        'flagged': id == 5 ? 1 : 0,
      },
  ];

  /// Lượt 1 có góp ý, lượt 2 AI không chấm được.
  final turns = <Map<String, Object?>>[
    {
      'turn_id': 71,
      'turn_no': 1,
      'transcript': 'I go to airport yesterday.',
      'ai_reply': 'Of course. Anything else?',
      'feedback': {
        'status': 'yellow',
        'praise_vi': 'Bạn nói rõ ý.',
        'corrected': 'I went to the airport yesterday.',
        'errors': [
          {
            'span': 'go',
            'correction': 'went',
            'type': 'tense',
            'explanation_vi': 'Việc đã qua dùng quá khứ.',
          },
        ],
        'relevance': {'label': 'partially_relevant', 'reason_vi': 'Lệch ý.'},
        'vocab': {
          'used': ['order'],
          'unused': <String>[],
        },
        'fluency': null,
        'milestones_reached': <String>[],
      },
      'raw': {
        'grammar': {'corrected': 'I went to the airport yesterday.'},
      },
      'flag': null,
    },
    {
      'turn_id': 72,
      'turn_no': 2,
      'transcript': 'Thank you.',
      'ai_reply': null,
      'feedback': null,
      'raw': null,
      'flag': null,
    },
  ];

  /// Nhập vai có hai phiên bản (đang dùng v2), phân tích có một.
  final prompts = [
    prompt(13, 'analysis', 1, active: true),
    prompt(12, 'roleplay', 2, active: true),
    prompt(11, 'roleplay', 1),
  ];

  static Map<String, Object> prompt(
    int id,
    String kind,
    int version, {
    bool active = false,
  }) => {
    'id': id,
    'kind': kind,
    'version': version,
    'content': 'Nội dung $kind $version',
    'note': 'Ghi chú $version',
    'is_active': active,
    'created_at': '2026-12-27T05:00:00+00:00',
  };

  final stats = [
    {
      'model': 'gemini-3.5-flash-lite',
      'is_primary': true,
      'calls': 1000,
      'p50_ms': 1010,
      'p95_ms': 1901,
      'errors': 7,
      'timeouts': 3,
      'invalid_json': 4,
      'tokens_in': 97000,
      'tokens_out': 19400,
      'cost_usd': 0.0573,
      'cost_per_1000_turns': 1.2,
      'warn': true,
    },
    {
      'model': 'mo-hinh-la',
      'is_primary': false,
      'calls': 40,
      'p50_ms': 410,
      'p95_ms': 761,
      'errors': 0,
      'timeouts': 0,
      'invalid_json': 0,
      'tokens_in': 0,
      'tokens_out': 0,
      'cost_usd': 0,
      'cost_per_1000_turns': null,
      'warn': false,
    },
  ];

  /// 25 lời gọi, 5 lời gọi đầu có đủ các loại kết quả.
  final calls30Days = [
    for (var i = 0; i < 25; i++)
      {
        'created_at': '2026-12-27T05:00:00+00:00',
        'model': 'gemini-3.5-flash-lite',
        'kind': i.isEven ? 'roleplay' : 'analysis',
        'attempt': i == 1 ? 2 : 1,
        'status':
            const {2: 'timeout', 3: 'invalid_json', 4: 'error'}[i] ?? 'ok',
        'latency_ms': 820,
        'tokens_in': 1000,
        'tokens_out': 200,
        'cost_usd': 0.0003,
      },
  ];

  static const csv =
      'thoi_gian,mo_hinh\r\n2026-12-27T12:00:00+07:00,gemini\r\n';

  /// Một trang của [rows] như máy chủ thật trả.
  static Map<String, dynamic> paged(List<Object?> rows, Map<String, String> q) {
    final size = int.parse(q['page_size'] ?? '20');
    final skip = (int.parse(q['page'] ?? '1') - 1) * size;
    return {'items': rows.skip(skip).take(size).toList(), 'total': rows.length};
  }

  late final api = AdminApi(MockClient(_answer));

  /// Các lời gọi khớp 'PHƯƠNG THỨC đường dẫn'.
  List<Map<String, dynamic>> sent(String call) => [
    for (final (name, body) in calls)
      if (name == call) body,
  ];

  Future<http.Response> _answer(http.Request r) async {
    final name = '${r.method} ${r.url.path.replaceFirst('/api/v1', '')}';
    calls.add((
      name,
      r.body.isEmpty
          ? {...r.url.queryParameters}
          : jsonDecode(r.body) as Map<String, dynamic>,
    ));
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (error case (final status, final code, final message)) {
      error = null;
      if (status == 0) throw http.ClientException('mất mạng');
      return _json(status, {'code': code, 'message_vi': message});
    }
    var answer = answers[name];
    if (answer is Function) answer = answer(r.url.queryParameters);
    if (answer is String) return http.Response(answer, 200);
    return answer == null ? http.Response('', 204) : _json(200, answer);
  }

  http.Response _json(int status, Object body) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);
}

/// Màn đăng nhập có linh vật cử động mãi nên không dùng pumpAndSettle được.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// Phông mặc định của bài kiểm tra vẽ mỗi chữ thành một ô vuông nên bảng rộng gấp
/// đôi thực tế. Nạp phông thật để biết cửa sổ có chứa vừa không.
Future<void> loadAppFont() async {
  final font = FontLoader('Nunito');
  for (final f in Directory('assets/fonts').listSync().whereType<File>()) {
    if (f.path.endsWith('.ttf')) {
      font.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
  }
  await font.load();
}

/// Mở web quản trị ở cửa sổ máy tính.
Future<void> openAdmin(
  WidgetTester tester,
  FakeAdminServer server, {
  Size size = const Size(1440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AdminApp(api: server.api));
  await settle(tester);
}

/// Mở một trang bằng biểu tượng trên menu; cửa sổ hẹp thì menu không có chữ.
Future<void> openPage(WidgetTester tester, IconData icon) async {
  await tester.tap(find.byIcon(icon).first);
  await settle(tester);
}

/// Chọn một mục trong ô thả xuống có nhãn [label].
Future<void> choose(WidgetTester tester, String label, String option) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^$label')).first);
  await settle(tester);
  await tapText(tester, option);
}

Future<void> signIn(WidgetTester tester) async {
  await tester.enterText(field('Email'), 'qt@example.com');
  await tester.enterText(field('Mật khẩu'), 'mat-khau');
  await tapText(tester, 'Đăng nhập');
}

Finder field(String label) => find.widgetWithText(TextFormField, label);
