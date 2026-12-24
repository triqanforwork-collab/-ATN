import 'session.dart';

/// Kết quả khảo sát đầu vào của người học.
class SurveyResult {
  final String level;
  final String goal;
  final String field;
  final int minutesPerDay;
  final List<String> selfWeaknesses;

  const SurveyResult({
    required this.level,
    required this.goal,
    required this.field,
    required this.minutesPerDay,
    required this.selfWeaknesses,
  });

  SurveyResult copyWith({String? level}) {
    return SurveyResult(
      level: level ?? this.level,
      goal: goal,
      field: field,
      minutesPerDay: minutesPerDay,
      selfWeaknesses: selfWeaknesses,
    );
  }

  factory SurveyResult.fromJson(Map<String, dynamic> json) {
    return SurveyResult(
      level: json['level'] as String,
      goal: json['goal'] as String,
      field: (json['field'] as String?) ?? '',
      minutesPerDay: json['minutes_per_day'] as int,
      selfWeaknesses: List<String>.from(json['self_weaknesses'] as List),
    );
  }
}

/// Số lần mắc một loại lỗi trong hồ sơ lỗi của người học.
class ErrorProfileItem {
  final String type;
  final int count;

  const ErrorProfileItem({required this.type, required this.count});

  factory ErrorProfileItem.fromJson(Map<String, dynamic> json) {
    return ErrorProfileItem(
      type: json['type'] as String,
      count: json['count'] as int,
    );
  }
}

/// Một tình huống được gợi ý kèm lý do tiếng Việt.
class Recommendation {
  final String scenarioId;
  final String reasonVi;

  const Recommendation({required this.scenarioId, required this.reasonVi});

  factory Recommendation.fromJson(Map<String, dynamic> json) {
    return Recommendation(
      scenarioId: json['scenario_id'] as String,
      reasonVi: json['reason_vi'] as String,
    );
  }
}

/// Một mục trong lịch sử các phiên luyện tập đã qua.
class SessionHistoryItem {
  final String scenarioId;
  final String date;
  final String mode;

  /// Bản tổng kết đã lưu, mở lại từ Lịch sử (FR-SUM-05).
  final SessionSummary summary;

  /// Các lượt nói, để xem lại góp ý; phiên không lưu lượt thì rỗng.
  final List<Turn> turns;

  int get avgScore => summary.scores.average;

  const SessionHistoryItem({
    required this.scenarioId,
    required this.date,
    required this.mode,
    required this.summary,
    this.turns = const [],
  });

  factory SessionHistoryItem.fromJson(Map<String, dynamic> json) {
    return SessionHistoryItem(
      scenarioId: json['scenario_id'] as String,
      date: json['date'] as String,
      mode: json['mode'] as String,
      summary: SessionSummary.fromJson(json['summary'] as Map<String, dynamic>),
      turns: [
        for (final t in json['turns'] as List? ?? [])
          Turn.fromJson(t as Map<String, dynamic>),
      ],
    );
  }
}

/// Số lỗi một loại ở đầu và cuối khoảng 4 tuần (màn Lịch sử, ACC-01).
class ErrorTrendItem {
  final String type;
  final int from;
  final int to;

  const ErrorTrendItem({
    required this.type,
    required this.from,
    required this.to,
  });

  factory ErrorTrendItem.fromJson(Map<String, dynamic> json) {
    return ErrorTrendItem(
      type: json['type'] as String,
      from: json['from'] as int,
      to: json['to'] as int,
    );
  }
}

/// Hồ sơ người học tổng hợp từ mock_user.json.
class UserProfile {
  final String email;
  final String consentDate;
  final SurveyResult survey;
  final List<ErrorProfileItem> errorProfile;
  final List<ErrorTrendItem> errorTrend;
  final List<Recommendation> recommendations;
  final List<SessionHistoryItem> history;

  /// Các ngày đã học, dạng `yyyy-mm-dd` (tính chuỗi ngày học).
  final List<String> practiceDates;

  /// Mã thẻ từ vựng / chủ điểm ngữ pháp → số bài đã xong. Có mặt = đã mở học.
  final Map<String, int> learningProgress;

  const UserProfile({
    required this.practiceDates,
    required this.learningProgress,
    required this.email,
    required this.consentDate,
    required this.survey,
    required this.errorProfile,
    required this.errorTrend,
    required this.recommendations,
    required this.history,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      practiceDates: List<String>.from(json['practice_dates'] as List),
      learningProgress: Map<String, int>.from(
        json['learning_progress'] as Map,
      ),
      email: json['email'] as String,
      consentDate: json['consent_date'] as String,
      errorTrend: (json['error_trend'] as List)
          .map((item) => ErrorTrendItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      survey: SurveyResult.fromJson(json['survey'] as Map<String, dynamic>),
      errorProfile: (json['error_profile'] as List)
          .map(
            (item) => ErrorProfileItem.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      recommendations: (json['recommendations'] as List)
          .map((item) => Recommendation.fromJson(item as Map<String, dynamic>))
          .toList(),
      history: (json['history'] as List)
          .map(
            (item) => SessionHistoryItem.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}
