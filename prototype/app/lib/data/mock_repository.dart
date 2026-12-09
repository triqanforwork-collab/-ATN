import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/auth_session.dart';
import '../models/scenario.dart';
import '../models/session.dart';
import '../models/user_profile.dart';

/// Đầu mối duy nhất đọc dữ liệu mock từ assets/mock/ cho toàn bộ ứng dụng.
class MockRepository {
  /// [savedSession] giả lập phiên đăng nhập đã lưu từ lần mở app trước.
  MockRepository({AuthSession? savedSession}) : _session = savedSession;

  AuthSession? _session;

  /// Phiên đăng nhập hiện tại; null nghĩa là chưa đăng nhập (UR-27).
  AuthSession? get savedSession => _session;

  void saveSession(AuthSession session) => _session = session;

  void clearSession() => _session = null;

  void markSurveyCompleted() =>
      _session = _session?.copyWith(surveyCompleted: true);

  List<Scenario>? _scenariosCache;
  MockSession? _sessionCache;
  UserProfile? _userProfileCache;

  /// Đọc danh sách tình huống từ assets/mock/scenarios.json.
  Future<List<Scenario>> getScenarios() async {
    if (_scenariosCache != null) {
      return _scenariosCache!;
    }
    final raw = await rootBundle.loadString('assets/mock/scenarios.json');
    final decoded = jsonDecode(raw) as List<dynamic>;
    _scenariosCache = decoded
        .map((item) => Scenario.fromJson(item as Map<String, dynamic>))
        .toList();
    return _scenariosCache!;
  }

  /// Đọc phiên hội thoại mẫu từ assets/mock/mock_session.json.
  Future<MockSession> getMockSession() async {
    if (_sessionCache != null) {
      return _sessionCache!;
    }
    final raw = await rootBundle.loadString('assets/mock/mock_session.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _sessionCache = MockSession.fromJson(decoded);
    return _sessionCache!;
  }

  /// Đọc hồ sơ người học mẫu từ assets/mock/mock_user.json.
  Future<UserProfile> getUserProfile() async {
    if (_userProfileCache != null) {
      return _userProfileCache!;
    }
    final raw = await rootBundle.loadString('assets/mock/mock_user.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _userProfileCache = UserProfile.fromJson(decoded);
    return _userProfileCache!;
  }
}
