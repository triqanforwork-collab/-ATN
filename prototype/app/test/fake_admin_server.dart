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
  /// gọi với các tham số trên đường dẫn. Không có trong bảng thì trả 204.
  late final answers = <String, Object?>{
    'POST /admin/login': {
      'token': 'jwt-quan-tri',
      'admin': {'id': 1, 'full_name': 'Quản Trị', 'email': 'qt@example.com'},
    },
    'GET /admin/overview': overview,
    'GET /admin/scenarios': {'items': scenarios, 'total': scenarios.length},
    'GET /admin/users': (Map<String, String> q) => paged(users, q),
  };

  /// (mã HTTP, code, message_vi) cho lời gọi kế tiếp; mã 0 là mất mạng.
  (int, String, String)? error;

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
    if (error case (final status, final code, final message)) {
      error = null;
      if (status == 0) throw http.ClientException('mất mạng');
      return _json(status, {'code': code, 'message_vi': message});
    }
    var answer = answers[name];
    if (answer is Function) answer = answer(r.url.queryParameters);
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
