// Dữ liệu màn Lộ trình ôn tập: thẻ từ vựng, chủ điểm ngữ pháp, bảng IPA.

class VocabWord {
  final String word;
  final String ipa;
  final String meaningVi;
  final String example;

  const VocabWord({
    required this.word,
    required this.ipa,
    required this.meaningVi,
    required this.example,
  });

  factory VocabWord.fromJson(Map<String, dynamic> json) => VocabWord(
    word: json['word'] as String,
    ipa: json['ipa'] as String,
    meaningVi: json['meaning_vi'] as String,
    example: json['example'] as String,
  );
}

/// Một bài trong thẻ từ vựng (vài từ cùng chủ đề nhỏ).
class VocabLesson {
  final String id;
  final String titleVi;
  final List<VocabWord> words;

  const VocabLesson({
    required this.id,
    required this.titleVi,
    required this.words,
  });

  factory VocabLesson.fromJson(Map<String, dynamic> json) => VocabLesson(
    id: json['id'] as String,
    titleVi: json['title_vi'] as String,
    words: (json['words'] as List)
        .map((e) => VocabWord.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

/// Thẻ từ vựng theo chủ đề và cấp độ, gồm nhiều bài.
class VocabDeck {
  final String id;
  final String level;
  final String titleVi;
  final List<VocabLesson> lessons;

  const VocabDeck({
    required this.id,
    required this.level,
    required this.titleVi,
    required this.lessons,
  });

  factory VocabDeck.fromJson(Map<String, dynamic> json) => VocabDeck(
    id: json['id'] as String,
    level: json['level'] as String,
    titleVi: json['title_vi'] as String,
    lessons: (json['lessons'] as List)
        .map((e) => VocabLesson.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

/// Chủ điểm ngữ pháp; [errorType] nối với loại lỗi trong hồ sơ lỗi (nếu có).
class GrammarTopic {
  final String id;
  final String titleVi;
  final String? errorType;
  final String summaryVi;
  final List<(String en, String vi)> examples;

  const GrammarTopic({
    required this.id,
    required this.titleVi,
    required this.errorType,
    required this.summaryVi,
    required this.examples,
  });

  factory GrammarTopic.fromJson(Map<String, dynamic> json) => GrammarTopic(
    id: json['id'] as String,
    titleVi: json['title_vi'] as String,
    errorType: json['error_type'] as String?,
    summaryVi: json['summary_vi'] as String,
    examples: [
      for (final e in json['examples'] as List)
        ((e as Map)['en'] as String, e['vi'] as String),
    ],
  );
}

class GrammarLevel {
  final String level;
  final String nameVi;
  final List<GrammarTopic> topics;

  const GrammarLevel({
    required this.level,
    required this.nameVi,
    required this.topics,
  });

  factory GrammarLevel.fromJson(Map<String, dynamic> json) => GrammarLevel(
    level: json['level'] as String,
    nameVi: json['name_vi'] as String,
    topics: (json['topics'] as List)
        .map((e) => GrammarTopic.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class IpaSound {
  final String symbol;
  final String word;
  final String wordIpa;

  const IpaSound({
    required this.symbol,
    required this.word,
    required this.wordIpa,
  });

  factory IpaSound.fromJson(Map<String, dynamic> json) => IpaSound(
    symbol: json['symbol'] as String,
    word: json['word'] as String,
    wordIpa: json['word_ipa'] as String,
  );
}

class IpaGroup {
  final String nameVi;
  final List<IpaSound> sounds;

  const IpaGroup({required this.nameVi, required this.sounds});

  factory IpaGroup.fromJson(Map<String, dynamic> json) => IpaGroup(
    nameVi: json['name_vi'] as String,
    sounds: (json['sounds'] as List)
        .map((e) => IpaSound.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

/// Toàn bộ nội dung lộ trình đọc từ assets/mock/learning_path.json.
class LearningPath {
  final List<VocabDeck> vocabDecks;
  final List<GrammarLevel> grammarLevels;
  final List<IpaGroup> ipaGroups;

  const LearningPath({
    required this.vocabDecks,
    required this.grammarLevels,
    required this.ipaGroups,
  });

  factory LearningPath.fromJson(Map<String, dynamic> json) => LearningPath(
    vocabDecks: (json['vocab_decks'] as List)
        .map((e) => VocabDeck.fromJson(e as Map<String, dynamic>))
        .toList(),
    grammarLevels: (json['grammar_levels'] as List)
        .map((e) => GrammarLevel.fromJson(e as Map<String, dynamic>))
        .toList(),
    ipaGroups: (json['ipa_groups'] as List)
        .map((e) => IpaGroup.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

/// Chuỗi ngày học hiện tại.
///
/// Luật: một ngày có ít nhất một phiên luyện hoặc một bài ôn là "đã học".
/// Hôm nay chưa học thì chuỗi tính tới hôm qua (chưa bị mất cho tới hết ngày).
int currentStreak(Set<DateTime> days, DateTime today) {
  var d = DateTime(today.year, today.month, today.day);
  if (!days.contains(d)) d = d.subtract(const Duration(days: 1));
  var n = 0;
  while (days.contains(d)) {
    n++;
    d = d.subtract(const Duration(days: 1));
  }
  return n;
}

/// Chuỗi dài nhất từng đạt.
int bestStreak(Set<DateTime> days) {
  final sorted = days.toList()..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final d in sorted) {
    run = (prev != null && d.difference(prev).inDays == 1) ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return best;
}
