/// Chế độ luyện hội thoại trong ứng dụng.
enum PracticeMode {
  practice,
  simulation,
}

/// Một mốc cần đạt trong tình huống hội thoại.
class Milestone {
  final String id;
  final String descriptionVi;

  const Milestone({
    required this.id,
    required this.descriptionVi,
  });

  factory Milestone.fromJson(Map<String, dynamic> json) {
    return Milestone(
      id: json['id'] as String,
      descriptionVi: json['description_vi'] as String,
    );
  }
}

/// Dữ liệu một tình huống luyện hội thoại tiếng Anh.
class Scenario {
  final String id;
  final String titleVi;
  final String titleEn;
  final String level;
  final String goal;
  final String descriptionVi;
  final String aiRole;
  final String userRole;
  final String openingLine;
  final List<String> targetVocab;
  final List<Milestone> milestones;
  final List<String> commonErrorTypes;

  const Scenario({
    required this.id,
    required this.titleVi,
    required this.titleEn,
    required this.level,
    required this.goal,
    required this.descriptionVi,
    required this.aiRole,
    required this.userRole,
    required this.openingLine,
    required this.targetVocab,
    required this.milestones,
    required this.commonErrorTypes,
  });

  factory Scenario.fromJson(Map<String, dynamic> json) {
    return Scenario(
      id: json['id'] as String,
      titleVi: json['title_vi'] as String,
      titleEn: json['title_en'] as String,
      level: json['level'] as String,
      goal: json['goal'] as String,
      descriptionVi: json['description_vi'] as String,
      aiRole: json['ai_role'] as String,
      userRole: json['user_role'] as String,
      openingLine: json['opening_line'] as String,
      targetVocab: List<String>.from(json['target_vocab'] as List),
      milestones: (json['milestones'] as List)
          .map((item) => Milestone.fromJson(item as Map<String, dynamic>))
          .toList(),
      commonErrorTypes: List<String>.from(json['common_error_types'] as List),
    );
  }
}
