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

  /// Tên trường trùng với `PUT /me/survey` và `GET /me`.
  Map<String, dynamic> toJson() => {
    'level': level,
    'goal': goal,
    'field': field,
    'minutes_per_day': minutesPerDay,
    'self_weaknesses': selfWeaknesses,
  };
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
  final List<ErrorProfileItem> errorProfile;
  final List<ErrorTrendItem> errorTrend;
  final List<SessionHistoryItem> history;

  const UserProfile({
    required this.errorProfile,
    required this.errorTrend,
    required this.history,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      errorTrend: (json['error_trend'] as List)
          .map((item) => ErrorTrendItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      errorProfile: (json['error_profile'] as List)
          .map(
            (item) => ErrorProfileItem.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      history: (json['history'] as List)
          .map(
            (item) => SessionHistoryItem.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}
