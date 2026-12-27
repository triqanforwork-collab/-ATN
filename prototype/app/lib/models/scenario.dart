/// Chế độ luyện hội thoại trong ứng dụng.
enum PracticeMode { practice, simulation }

/// Một mốc cần đạt trong tình huống hội thoại.
class Milestone {
  final String id;
  final String descriptionVi;

  const Milestone({required this.id, required this.descriptionVi});

  factory Milestone.fromJson(Map<String, dynamic> json) {
    return Milestone(
      id: json['id'] as String,
      descriptionVi: json['description_vi'] as String,
    );
  }
}

/// Một dòng trong danh sách tình huống (`GET /scenarios`).
class ScenarioItem {
  final String id;
  final String titleVi;
  final String level;
  final String goal;
  final int vocabCount;
  final int milestoneCount;

  const ScenarioItem({
    required this.id,
    required this.titleVi,
    required this.level,
    required this.goal,
    required this.vocabCount,
    required this.milestoneCount,
  });

  factory ScenarioItem.fromJson(Map<String, dynamic> json) => ScenarioItem(
    id: json['id'] as String,
    titleVi: json['title_vi'] as String,
    level: json['level'] as String,
    goal: json['goal'] as String,
    vocabCount: json['vocab_count'] as int,
    milestoneCount: json['milestone_count'] as int,
  );
}

/// Dữ liệu một tình huống luyện hội thoại tiếng Anh (`GET /scenarios/{id}`).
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

  /// Chỉ web quản trị có; máy chủ không gửi phần này cho người học.
  final List<String> commonErrorTypes;

  /// Những điều AI được phép nói ngoài mô tả, để không bịa. Cũng chỉ web quản
  /// trị có.
  final String aiFacts;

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
    this.commonErrorTypes = const [],
    this.aiFacts = '',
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
      commonErrorTypes: List<String>.from(
        json['common_error_types'] as List? ?? [],
      ),
      aiFacts: json['ai_facts'] as String? ?? '',
    );
  }

  /// Nội dung gửi lên khi thêm, sửa ở web quản trị. Mốc chỉ gửi mô tả, máy chủ
  /// tự đánh mã.
  Map<String, dynamic> toJson() => {
    'title_vi': titleVi,
    'title_en': titleEn,
    'level': level,
    'goal': goal,
    'description_vi': descriptionVi,
    'ai_role': aiRole,
    'user_role': userRole,
    'opening_line': openingLine,
    'target_vocab': targetVocab,
    'milestones': [for (final m in milestones) m.descriptionVi],
    'common_error_types': commonErrorTypes,
    'ai_facts': aiFacts,
  };
}
