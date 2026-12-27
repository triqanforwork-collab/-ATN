import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../data/api_client.dart';
import '../models/scenario.dart';

typedef AdminScenario = ({Scenario content, bool hidden, int sessions});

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

  /// Đọc phiên đã lưu lúc mở trang. Phiên đã hết hạn thì lời gọi đầu tiên sẽ
  /// nhận 401 và về màn đăng nhập.
  Future<void> restore() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw != null) _use(jsonDecode(raw) as Map<String, dynamic>);
    } on Exception {
      await _forget(); // dữ liệu hỏng, hoặc trình duyệt đổi khóa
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
    } on PlatformException {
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
    } on PlatformException {
      // Bộ nhớ không dùng được thì cũng không có gì để xóa.
    }
  }

  /// Mọi lời gọi đã đăng nhập đi qua đây: nhận 401 là hết phiên.
  Future<T> _signedIn<T>(Future<T> Function(String? token) send) async {
    final token = _token;
    try {
      return await send(token);
    } on ApiException catch (e) {
      // Lời gọi cũ trả lời muộn thì không được đá phiên vừa đăng nhập lại.
      if (e.status == 401 && token == _token) await _end(expired: true);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _call(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) => _signedIn((token) => _client.call(method, '/admin$path', body, token));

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
}
