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

  // --- Trạng thái giả lập trong bộ nhớ (backend sẽ lưu thật) ---

  /// Kết quả khảo sát vừa làm; null thì dùng khảo sát mẫu trong mock_user.json.
  SurveyResult? survey;

  /// Vừa xong khảo sát, chưa luyện phiên nào: trang chủ HOME-01a, lịch sử rỗng.
  bool isNewUser = false;

  /// Đã đồng ý xử lý dữ liệu (PRAC-02) và đã cấp quyền micro (PRAC-03c).
  bool consentGiven = false;
  bool micGranted = false;

  /// Bật sau một phiên luyện để demo hộp thoại gợi ý lên trình độ (HOME-02).
  /// ponytail: luật thật là "điểm cao ổn định 3 phiên", backend sẽ tính.
  bool levelUpPending = false;

  /// Khảo sát đang dùng: bản vừa làm hoặc bản mẫu.
  Future<SurveyResult> getSurvey() async =>
      survey ?? (await getUserProfile()).survey;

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
