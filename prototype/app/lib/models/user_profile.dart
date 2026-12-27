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
