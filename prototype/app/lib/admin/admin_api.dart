import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../data/api_client.dart';
import '../models/scenario.dart';
import '../models/session.dart';

typedef AdminScenario = ({Scenario content, bool hidden, int sessions});

/// Số dòng mỗi trang của các danh sách (FR-ADM-09).
const pageSize = 20;

/// Một trang của danh sách; [page] là trang thật sự trả về.
typedef Paged<T> = ({List<T> items, int total, int page});

/// Số liệu trang tổng quan. [days]: 14 ngày gần nhất, cuối là hôm nay;
/// [errors]: (loại lỗi, số lần trong 30 ngày), nhiều nhất đứng trước;
/// [flagged]: các phiên có góp ý vừa bị đánh dấu là sai.
typedef Overview = ({
  int users,
  int activeUsers,
  int sessions,
  int sessions7Days,
  int visibleScenarios,
  double aiCostUsd,
  List<(DateTime, int)> days,
  int practice,
  int simulation,
  List<(String, int)> errors,
  List<({int sessionId, String user, String scenario, int turns})> flagged,
});

/// Người học ở trang Người dùng. [level], [goal] trống khi chưa làm khảo sát;
/// [provider]: google, email hoặc phone.
typedef AdminUser = ({
  int id,
  String name,
  String contact,
  String provider,
  String? level,
  String? goal,
  int sessions,
  DateTime lastActive,
  bool locked,
});

/// Một phiên luyện. [score] trống khi chưa kết thúc hoặc không lượt nào chấm
/// được; [models] là các mô hình đã chấm; [flagged] là số lượt bị đánh dấu.
typedef AdminSession = ({
  int id,
  DateTime startedAt,
  String user,
  String scenario,
  String mode,
  int turns,
  int? score,
  List<String> models,
  int flagged,
});

/// Một lượt nói kèm đầu ra thô của AI; [raw] trống khi chưa chấm được, [flag]
/// trống khi góp ý không bị đánh dấu là sai.
typedef AdminTurn = ({int no, Turn turn, Object? raw, TurnFlag? flag});

/// [by] trống khi tài khoản của người đánh dấu đã bị xóa.
typedef TurnFlag = ({String? note, String? by, DateTime at});

/// Số liệu 30 ngày của một mô hình. [costPer1000Turns] trống khi chưa có đủ cả
/// lời gọi nhập vai lẫn phân tích; [warn] là tỉ lệ lỗi tới ngưỡng cảnh báo.
typedef LlmStats = ({
  String model,
  bool primary,
  int calls,
  int p50Ms,
  int p95Ms,
  int errors,
  int timeouts,
  int invalidJson,
  int tokensIn,
  int tokensOut,
  double costUsd,
  double? costPer1000Turns,
  bool warn,
});

/// Một lời gọi AI. [kind]: roleplay hoặc analysis; [status]: ok, timeout,
/// invalid_json hoặc error; [attempt] từ 2 là lần thử lại.
typedef LlmCall = ({
  DateTime at,
  String model,
  String kind,
  int attempt,
  String status,
  int latencyMs,
  int tokensIn,
  int tokensOut,
  double costUsd,
});

/// Một phiên bản prompt. [kind]: roleplay hoặc analysis; [active] là bản các
/// phiên luyện mới đang dùng.
typedef PromptVersion = ({
  int id,
  String kind,
  int version,
  String content,
  String note,
  bool active,
  DateTime at,
});

/// Phiên đăng nhập và các lời gọi máy chủ của web quản trị (backend/app/admin.py).
/// Chỉ báo cho nơi nghe khi đăng nhập, đăng xuất hoặc hết phiên.
class AdminApi extends ChangeNotifier {
  AdminApi([http.Client? client]) : _client = ApiClient(client);

  final ApiClient _client;
  static const _storage = FlutterSecureStorage();
  static const _storageKey = 'admin_session';

  String? _token;
  String name = '';
  String email = '';

  /// Vừa bị đưa về màn đăng nhập vì hết phiên.
  bool expired = false;

  bool get signedIn => _token != null;

  /// Lần gọi máy chủ gần nhất, để [keepAlive] không gọi quá dày.
  DateTime lastCall = DateTime.now();

  /// Trang đang mở có chữ chưa lưu: menu hỏi trước khi sang trang khác.
  bool unsaved = false;

  /// Đọc phiên đã lưu lúc mở trang. Phiên đã hết hạn thì lời gọi đầu tiên sẽ
  /// nhận 401 và về màn đăng nhập.
  Future<void> restore() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw != null) _use(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      // Dữ liệu hỏng, hoặc trình duyệt đổi khóa. Bộ nhớ trình duyệt hỏng thì
      // báo lỗi không phải Exception, nên ở lớp này đều bắt Object.
      await _forget();
    }
  }

  Future<void> login(String email, String password) async {
    final body = await _client.call('POST', '/admin/login', {
      'identifier': email,
      'password': password,
    });
    final admin = body['admin'] as Map<String, dynamic>;
    final session = {
      'token': body['token'],
      'name': admin['full_name'],
      'email': admin['email'],
    };
    _use(session);
    expired = false;
    notifyListeners();
    try {
      await _storage.write(key: _storageKey, value: jsonEncode(session));
    } on Object {
      // Không lưu được thì vẫn dùng tiếp, chỉ là tải lại trang phải đăng nhập.
    }
  }

  /// Mất mạng vẫn thoát được trên máy này; JWT tự hết hạn sau 30 phút để yên.
  Future<void> logout() async {
    final token = _token;
    await _end(expired: false);
    try {
      await _client.call('POST', '/auth/logout', null, token);
    } on ApiException {
      // Đã xóa trên máy là đủ.
    }
  }

  void _use(Map<String, dynamic> session) {
    _token = session['token'] as String;
    name = session['name'] as String;
    email = session['email'] as String;
  }

  Future<void> _end({required bool expired}) async {
    _token = null;
    this.expired = expired;
    notifyListeners();
    await _forget();
  }

  Future<void> _forget() async {
    try {
      await _storage.delete(key: _storageKey);
    } on Object {
      // Bộ nhớ không dùng được thì cũng không có gì để xóa.
    }
  }

  /// Mọi lời gọi đã đăng nhập đi qua đây: nhận 401 là hết phiên.
  Future<T> _signedIn<T>(Future<T> Function(String? token) send) async {
    final token = _token;
    lastCall = DateTime.now();
    try {
      return await send(token);
    } on ApiException catch (e) {
      // Lời gọi cũ trả lời muộn thì không được đá phiên vừa đăng nhập lại.
      if (e.status == 401 && token == _token) await _end(expired: true);
      rethrow;
    }
  }

  /// Gõ chữ, bấm chuột cũng là đang thao tác (FR-ADM-02), nhưng máy chủ chỉ tính
  /// 30 phút theo lời gọi. Vì vậy ai đang soạn thì 5 phút báo cho máy chủ một lần.
  Future<void> keepAlive() async {
    if (!signedIn ||
        DateTime.now().difference(lastCall) < const Duration(minutes: 5)) {
      return;
    }
    try {
      await _signedIn((token) => _client.call('GET', '/me', null, token));
    } on ApiException {
      // Mất mạng thì lần sau báo lại; hết phiên thì đã về màn đăng nhập.
    }
  }

  Future<Map<String, dynamic>> _call(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) => _signedIn((token) => _client.call(method, '/admin$path', body, token));

  /// Lấy một trang. Trang vừa bị xóa hết dòng thì lấy trang cuối còn dòng.
  Future<Paged<T>> _page<T>(
    String path,
    Map<String, String?> filters,
    int page,
    T Function(Map<String, dynamic> row) read,
  ) async {
    final query = {
      for (final MapEntry(:key, :value) in filters.entries)
        if (value != null && value.isNotEmpty) key: value,
      'page': '$page',
      'page_size': '$pageSize',
    };
    final body = await _call(
      'GET',
      '${Uri(path: path, queryParameters: query)}',
    );
    final items = [
      for (final row in (body['items'] as List).cast<Map<String, dynamic>>())
        read(row),
    ];
    final total = body['total'] as int;
    if (items.isEmpty && total > 0 && page > 1) {
      return _page(path, filters, (total - 1) ~/ pageSize + 1, read);
    }
    return (items: items, total: total, page: page);
  }

  // --- Tổng quan (UR-22) ---

  Future<Overview> overview() async {
    final o = await _call('GET', '/overview');
    final users = o['users'] as Map<String, dynamic>;
    final sessions = o['sessions'] as Map<String, dynamic>;
    final modes = o['modes'] as Map<String, dynamic>;
    return (
      users: users['total'] as int,
      activeUsers: users['active'] as int,
      sessions: sessions['total'] as int,
      sessions7Days: sessions['last_7_days'] as int,
      visibleScenarios: o['visible_scenarios'] as int,
      aiCostUsd: (o['ai_cost_usd'] as num).toDouble(),
      days: [
        for (final d in o['sessions_by_day'] as List)
          (DateTime.parse(d['date'] as String), d['count'] as int),
      ],
      practice: modes['practice'] as int,
      simulation: modes['simulation'] as int,
      errors: [
        for (final e in o['errors'] as List)
          (e['type'] as String, e['count'] as int),
      ],
      flagged: [
        for (final f in o['flagged'] as List)
          (
            sessionId: f['session_id'] as int,
            user: f['user_name'] as String,
            scenario: f['scenario_title_vi'] as String,
            turns: f['turns'] as int,
          ),
      ],
    );
  }

  // --- Tình huống (UR-20) ---

  /// Mọi tình huống chưa xóa, mới sửa đứng trước.
  Future<List<AdminScenario>> scenarios() async {
    final body = await _call('GET', '/scenarios');
    return [
      for (final s in (body['items'] as List).cast<Map<String, dynamic>>())
        (
          content: Scenario.fromJson(s),
          hidden: s['status'] == 'hidden',
          sessions: s['sessions'] as int,
        ),
    ];
  }

  /// [Scenario.id] trống là thêm mới, máy chủ tự đặt mã.
  Future<void> saveScenario(Scenario s) => s.id.isEmpty
      ? _call('POST', '/scenarios', s.toJson())
      : _call('PUT', '/scenarios/${s.id}', s.toJson());

  /// [status]: visible, hidden hoặc deleted.
  Future<void> setScenarioStatus(String id, String status) =>
      _call('PATCH', '/scenarios/$id/status', {'status': status});

  // --- Người dùng (UR-21) ---

  /// [status]: active hoặc locked.
  Future<Paged<AdminUser>> users({
    String q = '',
    String? level,
    String? status,
    int page = 1,
  }) => _page(
    '/users',
    {'q': q, 'level': level, 'status': status},
    page,
    (u) => (
      id: u['id'] as int,
      name: u['full_name'] as String,
      contact: u['contact'] as String,
      provider: u['provider'] as String,
      level: u['level'] as String?,
      goal: u['goal'] as String?,
      sessions: u['sessions'] as int,
      lastActive: DateTime.parse(u['last_active_at'] as String).toLocal(),
      locked: u['is_locked'] as bool,
    ),
  );

  Future<void> setUserLocked(int id, bool locked) =>
      _call('PATCH', '/users/$id', {'is_locked': locked});

  Future<void> deleteUser(int id) => _call('DELETE', '/users/$id');

  // --- Phiên luyện (UR-23) ---

  Future<Paged<AdminSession>> sessions({
    String? mode,
    bool flagged = false,
    int page = 1,
  }) => _page(
    '/sessions',
    {'mode': mode, 'flagged': flagged ? 'true' : null},
    page,
    _session,
  );

  Future<({AdminSession session, List<AdminTurn> turns})> session(
    int id,
  ) async {
    final body = await _call('GET', '/sessions/$id');
    return (
      // Máy chủ trả các lượt ở chỗ của số lượt.
      session: _session({...body, 'turns': (body['turns'] as List).length}),
      turns: [
        for (final t in (body['turns'] as List).cast<Map<String, dynamic>>())
          (
            no: t['turn_no'] as int,
            turn: Turn.fromJson(t),
            raw: t['raw'],
            flag: _flag(t['flag'] as Map<String, dynamic>?),
          ),
      ],
    );
  }

  static TurnFlag? _flag(Map<String, dynamic>? f) => f == null
      ? null
      : (
          note: f['note'] as String?,
          by: f['by'] as String?,
          at: DateTime.parse(f['at'] as String).toLocal(),
        );

  /// Đánh dấu góp ý của một lượt là sai (UR-26).
  Future<void> flagTurn(int turnId, String note) =>
      _call('PUT', '/turns/$turnId/flag', {'note': note});

  Future<void> unflagTurn(int turnId) => _call('DELETE', '/turns/$turnId/flag');

  static AdminSession _session(Map<String, dynamic> s) => (
    id: s['id'] as int,
    startedAt: DateTime.parse(s['started_at'] as String).toLocal(),
    user: s['user_name'] as String,
    scenario: s['scenario_title_vi'] as String,
    mode: s['mode'] as String,
    turns: s['turns'] as int,
    score: s['score'] as int?,
    models: List<String>.from(s['models'] as List),
    flagged: s['flagged'] as int,
  );

  // --- Theo dõi AI (UR-24) ---

  /// Mô hình được gọi nhiều nhất đứng trước.
  Future<List<LlmStats>> llmStats() async {
    final body = await _call('GET', '/llm/stats');
    return [
      for (final m in (body['items'] as List).cast<Map<String, dynamic>>())
        (
          model: m['model'] as String,
          primary: m['is_primary'] as bool,
          calls: m['calls'] as int,
          p50Ms: m['p50_ms'] as int,
          p95Ms: m['p95_ms'] as int,
          errors: m['errors'] as int,
          timeouts: m['timeouts'] as int,
          invalidJson: m['invalid_json'] as int,
          tokensIn: m['tokens_in'] as int,
          tokensOut: m['tokens_out'] as int,
          costUsd: (m['cost_usd'] as num).toDouble(),
          costPer1000Turns: (m['cost_per_1000_turns'] as num?)?.toDouble(),
          warn: m['warn'] as bool,
        ),
    ];
  }

  Future<Paged<LlmCall>> llmCalls(int page) => _page(
    '/llm/calls',
    const {},
    page,
    (c) => (
      at: DateTime.parse(c['created_at'] as String).toLocal(),
      model: c['model'] as String,
      kind: c['kind'] as String,
      attempt: c['attempt'] as int,
      status: c['status'] as String,
      latencyMs: c['latency_ms'] as int,
      tokensIn: c['tokens_in'] as int,
      tokensOut: c['tokens_out'] as int,
      costUsd: (c['cost_usd'] as num).toDouble(),
    ),
  );

  Future<Uint8List> llmCallsCsv() => _signedIn(
    (token) => _client.bytes(
      _client.request('GET', '/admin/llm/calls.csv', null),
      token,
      const Duration(minutes: 1),
    ),
  );

  // --- Prompt theo phiên bản (UR-26) ---

  /// Trong mỗi loại, phiên bản mới đứng trước.
  Future<List<PromptVersion>> prompts() async {
    final body = await _call('GET', '/prompts');
    return [
      for (final p in body['items'] as List) _prompt(p as Map<String, dynamic>),
    ];
  }

  /// Lưu thành phiên bản mới, chưa dùng ngay.
  Future<PromptVersion> addPrompt(
    String kind,
    String content,
    String note,
  ) async => _prompt(
    await _call('POST', '/prompts', {
      'kind': kind,
      'content': content,
      'note': note,
    }),
  );

  Future<void> activatePrompt(int id) => _call('PUT', '/prompts/$id/active');

  static PromptVersion _prompt(Map<String, dynamic> p) => (
    id: p['id'] as int,
    kind: p['kind'] as String,
    version: p['version'] as int,
    content: p['content'] as String,
    note: p['note'] as String,
    active: p['is_active'] as bool,
    at: DateTime.parse(p['created_at'] as String).toLocal(),
  );
}
