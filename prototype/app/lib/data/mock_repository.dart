import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_session.dart';
import '../models/learning.dart';
import '../models/scenario.dart';
import '../models/session.dart';
import '../models/user_profile.dart';

/// Đầu mối duy nhất đọc dữ liệu mock từ assets/mock/ cho toàn bộ ứng dụng.
class MockRepository {
  /// [savedSession] giả lập phiên đăng nhập đã lưu từ lần mở app trước.
  ///
  /// Màn đồng ý xử lý dữ liệu nằm cuối luồng khảo sát lần đầu, nên phiên đã
  /// lưu có `surveyCompleted` coi như đã đồng ý (backend sẽ lưu ngày đồng ý).
  MockRepository({AuthSession? savedSession})
    : _session = savedSession,
      consentGiven = savedSession?.surveyCompleted ?? false;

  AuthSession? _session;

  /// Phiên đăng nhập hiện tại; null nghĩa là chưa đăng nhập (UR-27).
  AuthSession? get savedSession => _session;

  /// Đồng ý xử lý dữ liệu đi theo tài khoản: đăng nhập tài khoản chưa làm
  /// khảo sát thì phải hỏi lại, không dùng sự đồng ý của người trước.
  void saveSession(AuthSession session) {
    _session = session;
    consentGiven = session.surveyCompleted;
  }

  void clearSession() => _session = null;

  void markSurveyCompleted() =>
      _session = _session?.copyWith(surveyCompleted: true);

  // --- Trạng thái giả lập trong bộ nhớ (backend sẽ lưu thật) ---

  /// Kết quả khảo sát vừa làm; null thì dùng khảo sát mẫu trong mock_user.json.
  SurveyResult? survey;

  /// Vừa xong khảo sát, chưa luyện phiên nào: trang chủ HOME-01a, lịch sử rỗng.
  bool isNewUser = false;

  /// Đã đồng ý xử lý dữ liệu (PRAC-02) và đã cấp quyền micro (PRAC-03c).
  bool consentGiven;

  /// Ngày đồng ý (yyyy-MM-dd); null thì dùng ngày mẫu trong mock_user.json.
  String? consentDate;

  void giveConsent(DateTime day) {
    consentGiven = true;
    consentDate = day.toIso8601String().substring(0, 10);
  }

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
