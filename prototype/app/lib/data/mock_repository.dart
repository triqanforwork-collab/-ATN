import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_session.dart';
import '../models/learning.dart';
import '../models/scenario.dart';
import '../models/session.dart';
import '../models/user_profile.dart';
import 'auth_api.dart';

/// Đầu mối duy nhất đọc dữ liệu mock từ assets/mock/ cho toàn bộ ứng dụng.
class MockRepository {
  MockRepository({AuthSession? savedSession, AuthApi? api})
    : _session = savedSession,
      api = api ?? AuthApi();

  /// Tài khoản là phần dữ liệu thật đầu tiên (PB-25), phần còn lại vẫn là mock.
  final AuthApi api;

  AuthSession? _session;

  /// Phiên đăng nhập hiện tại; null nghĩa là chưa đăng nhập (UR-27).
  AuthSession? get savedSession => _session;

  // Kho mã hóa của hệ điều hành, vì có token trong tay là vào được tài khoản.
  static const _secure = FlutterSecureStorage();
  static const _sessionKey = 'session';

  /// Mở app: đọc phiên đã lưu và hỏi máy chủ xem còn hiệu lực không (UR-27).
  /// Không tới được máy chủ thì vẫn dùng phiên đã lưu, để mất mạng vẫn vào được.
  Future<void> restoreSession() async {
    final AuthSession saved;
    try {
      final raw = await _secure.read(key: _sessionKey);
      if (raw == null) return;
      saved = AuthSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return; // kho hỏng hoặc dữ liệu của bản cũ: coi như chưa đăng nhập
    }
    _session = saved;
    try {
      await saveSession(
        await api.me(saved.token).timeout(const Duration(seconds: 4)),
      );
    } on ApiException catch (e) {
      if (e.status == 401) await _forgetSession();
    } on TimeoutException {
      // dùng phiên đã lưu
    }
  }

  // ponytail: máy chủ chưa lưu khảo sát (PB-29), nên máy tự nhớ tài khoản nào
  // đã làm; không thì mỗi lần đăng nhập lại phải khảo sát lại và mất tiến độ ôn
  // tập. PB-29 xong thì bỏ, chỉ dùng survey_done của máy chủ.
  static const _surveyedKey = 'surveyed_accounts';

  /// Đăng nhập, đăng ký thành công: giữ phiên lại cho lần mở app sau.
  Future<void> saveSession(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    final surveyed = prefs.getStringList(_surveyedKey) ?? [];
    _session = session.copyWith(
      surveyCompleted:
          session.surveyCompleted || surveyed.contains('${session.id}'),
    );
    await _writeSession();
  }

  /// Kho hỏng (trình duyệt không HTTPS, thiếu thư viện…) thì vẫn vào được app,
  /// chỉ là lần sau phải đăng nhập lại.
  Future<void> _writeSession() async {
    try {
      await _secure.write(key: _sessionKey, value: jsonEncode(_session));
    } on Object catch (e) {
      debugPrint('Không lưu được phiên: ${e.runtimeType}');
    }
  }

  Future<void> _forgetSession() async {
    _session = null;
    try {
      await _secure.delete(key: _sessionKey);
    } on Object catch (e) {
      debugPrint('Không xóa được phiên: ${e.runtimeType}');
    }
  }

  /// Đăng xuất: xóa phiên trên máy ngay, rồi báo máy chủ thu hồi trên mọi
  /// thiết bị (FR-AUTH-12). Mất mạng thì phần thu hồi bị bỏ qua.
  Future<void> logout() async {
    final token = _session?.token;
    await _forgetSession();
    if (token == null) return;
    unawaited(
      api.logout(token).catchError((_) {}, test: (e) => e is ApiException),
    );
  }

  Future<void> markSurveyCompleted() async {
    final session = _session;
    if (session == null) return;
    _session = session.copyWith(surveyCompleted: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _surveyedKey,
      {...?prefs.getStringList(_surveyedKey), '${session.id}'}.toList(),
    );
    await _writeSession();
  }

  // --- Trạng thái giả lập trong bộ nhớ (backend sẽ lưu thật) ---

  /// Kết quả khảo sát vừa làm; null thì dùng khảo sát mẫu trong mock_user.json.
  SurveyResult? survey;

  /// Vừa xong khảo sát, chưa luyện phiên nào: trang chủ HOME-01a, lịch sử rỗng.
  bool isNewUser = false;

  /// Đã đồng ý xử lý dữ liệu (PRAC-02). Đi theo tài khoản, máy chủ giữ.
  bool get consentGiven => _session?.consentDate != null;

  /// Báo lỗi [ApiException] khi máy chủ chưa ghi nhận được.
  Future<void> giveConsent() async =>
      saveSession(await api.giveConsent(_session!.token));

  /// Đã cấp quyền micro (PRAC-03c).
  bool micGranted = false;

  /// Bật sau một phiên luyện để demo hộp thoại gợi ý lên trình độ (HOME-02).
  /// ponytail: luật thật là "điểm cao ổn định 3 phiên", backend sẽ tính.
  bool levelUpPending = false;

  // --- Cài đặt (ACC-04) ---
  PracticeMode defaultMode = PracticeMode.practice;
  double ttsSpeed = 1.0;
  bool reminderOn = true;
  String reminderTime = '20:00';

  // --- Chuỗi ngày học và tiến độ ôn tập ---
  // Lưu trên máy để tắt app không mất; lần đầu nạp từ mock_user.json.
  // ponytail: một bộ cho cả máy, backend có rồi thì lưu theo tài khoản
  // (bảng learning_progress).
  static const _progressKey = 'learning_progress';
  static const _datesKey = 'practice_dates';
  Set<DateTime>? _practiceDates;
  Map<String, int>? _progress;

  Future<Set<DateTime>> getPracticeDates() async {
    if (_practiceDates != null) return _practiceDates!;
    final prefs = await SharedPreferences.getInstance();
    final saved =
        prefs.getStringList(_datesKey) ??
        (await getUserProfile()).practiceDates;
    return _practiceDates ??= {for (final d in saved) DateTime.parse(d)};
  }

  Future<Map<String, int>> getLearningProgress() async {
    if (_progress != null) return _progress!;
    final raw = (await SharedPreferences.getInstance()).getString(_progressKey);
    final saved = raw == null
        ? (await getUserProfile()).learningProgress
        : (jsonDecode(raw) as Map).cast<String, int>();
    return _progress ??= Map.of(saved);
  }

  Future<void> _saveLearning() async {
    final progress = jsonEncode(await getLearningProgress());
    final dates = [
      for (final d in await getPracticeDates()) d.toIso8601String(),
    ];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_progressKey, progress);
    await prefs.setStringList(_datesKey, dates);
  }

  /// Tài khoản mới hoặc vừa xóa tài khoản: chưa học gì.
  Future<void> resetLearning() async {
    _progress = {};
    _practiceDates = {};
    await setMicConsent(false);
    await _saveLearning();
  }

  /// Ghi nhận hôm nay đã học (sau một phiên luyện hoặc một bài ôn).
  Future<void> markPracticedToday() async {
    final now = DateTime.now();
    (await getPracticeDates()).add(DateTime(now.year, now.month, now.day));
    await _saveLearning();
  }

  /// Mở một chủ điểm ngữ pháp lần đầu: đưa vào nhóm "đang học dở".
  Future<void> startLearning(String id) async {
    (await getLearningProgress()).putIfAbsent(id, () => 0);
    await _saveLearning();
  }

  /// Đánh dấu đã học một chủ điểm ngữ pháp.
  Future<void> completeTopic(String id) async {
    await _raise(id, 1);
    await markPracticedToday();
  }

  /// Từ vựng: đã xem [seen] thẻ đầu của bài [id]. Xem lại thẻ cũ không làm tụt.
  Future<void> saveCardsSeen(String id, int seen) => _raise(id, seen);

  /// Từ vựng: điểm phần trăm của bước [step] (`quiz` hoặc `dictation`), giữ
  /// lần cao nhất và tính hôm nay đã học.
  Future<void> saveStepScore(String id, String step, int percent) async {
    await _raise('$id:$step', percent);
    await markPracticedToday();
  }

  Future<void> _raise(String key, int value) async {
    final p = await getLearningProgress();
    if (value > (p[key] ?? -1)) p[key] = value;
    await _saveLearning();
  }

  /// Đã đồng ý gửi giọng nói tới dịch vụ nhận giọng nói của máy (mic trên thẻ).
  static const _micConsentKey = 'mic_consent';

  Future<bool> getMicConsent() async =>
      (await SharedPreferences.getInstance()).getBool(_micConsentKey) ?? false;

  Future<void> setMicConsent([bool value = true]) async {
    await (await SharedPreferences.getInstance()).setBool(
      _micConsentKey,
      value,
    );
  }

  LearningPath? _learningPathCache;

  /// Đọc nội dung lộ trình ôn tập từ assets/mock/learning_path.json.
  Future<LearningPath> getLearningPath() async {
    if (_learningPathCache != null) return _learningPathCache!;
    final raw = await rootBundle.loadString('assets/mock/learning_path.json');
    return _learningPathCache = LearningPath.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }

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
