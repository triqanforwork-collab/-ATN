// Dữ liệu và luật của lộ trình ôn tập: bài từ vựng, chủ điểm ngữ pháp, bảng IPA.

import 'dart:math';

class VocabWord {
  final String word;
  final String ipa;

  /// Mã từ loại, tên tiếng Việt ở `Labels.partsOfSpeech`.
  final String pos;
  final String meaningVi;
  final String example;
  final String exampleVi;

  /// Cách viết khác mà máy nhận giọng nói hay trả về ("20" cho "twenty").
  final List<String> accept;

  const VocabWord({
    required this.word,
    required this.ipa,
    required this.pos,
    required this.meaningVi,
    required this.example,
    required this.exampleVi,
    this.accept = const [],
  });

  factory VocabWord.fromJson(Map<String, dynamic> json) => VocabWord(
    word: json['word'] as String,
    ipa: json['ipa'] as String,
    pos: json['pos'] as String,
    meaningVi: json['meaning_vi'] as String,
    example: json['example'] as String,
    exampleVi: json['example_vi'] as String,
    accept: List<String>.from(json['accept'] as List? ?? const []),
  );
}

/// Một bài trên lộ trình từ vựng: một chủ đề, khoảng 15–20 từ.
class VocabLesson {
  final String id;
  final String level;
  final String titleVi;
  final String icon;
  final List<VocabWord> words;

  const VocabLesson({
    required this.id,
    required this.level,
    required this.titleVi,
    required this.icon,
    required this.words,
  });

  factory VocabLesson.fromJson(Map<String, dynamic> json) => VocabLesson(
    id: json['id'] as String,
    level: json['level'] as String,
    titleVi: json['title_vi'] as String,
    icon: json['icon'] as String,
    words: (json['words'] as List)
        .map((e) => VocabWord.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

/// Đúng từ ngần này phần trăm ở phần luyện tập thì xong bài, mở bài sau.
const quizPassPercent = 80;

/// Tiến độ một bài từ vựng, đọc từ bảng tiến độ chung.
///
/// Bảng lưu 3 khóa cho mỗi bài: `id` là số thẻ đã xem, `id:quiz` và
/// `id:dictation` là phần trăm đúng cao nhất.
class VocabProgress {
  final int cardsSeen;
  final int totalCards;
  final int? quizBest;
  final int? dictationBest;

  VocabProgress.of(Map<String, int> progress, VocabLesson lesson)
    : cardsSeen = progress[lesson.id] ?? 0,
      totalCards = lesson.words.length,
      quizBest = progress['${lesson.id}:quiz'],
      dictationBest = progress['${lesson.id}:dictation'];

  bool get started => cardsSeen > 0;
  bool get cardsDone => cardsSeen >= totalCards;
  bool get quizPassed => (quizBest ?? 0) >= quizPassPercent;
  bool get dictationDone => dictationBest != null;
}

/// Bài thứ [i] của một trình độ đã học được chưa: bài đầu luôn mở, bài sau mở
/// khi bài trước đã qua luyện tập. Bài đã học dở thì không khóa lại, kể cả khi
/// sau này có bài mới chèn vào trước nó.
bool isUnlocked(List<VocabLesson> lessons, int i, Map<String, int> progress) =>
    i == 0 ||
    VocabProgress.of(progress, lessons[i]).started ||
    VocabProgress.of(progress, lessons[i - 1]).quizPassed;

/// Một câu luyện tập: cho nghĩa chọn từ ([toEnglish]) hoặc ngược lại.
class QuizQuestion {
  final VocabWord word;
  final bool toEnglish;
  final List<String> options;

  const QuizQuestion(this.word, this.toEnglish, this.options);

  String get prompt => toEnglish ? word.meaningVi : word.word;
  String get answer => toEnglish ? word.word : word.meaningVi;
}

/// Ra đề từ các từ của bài: 10 câu (bài ít từ hơn thì mỗi từ một câu), xen kẽ
/// hai chiều, đáp án nhiễu lấy trong cùng bài.
List<QuizQuestion> buildQuiz(VocabLesson lesson, Random random) {
  final words = [...lesson.words]..shuffle(random);
  return [
    for (final (i, w) in words.take(10).indexed)
      () {
        // Từ cùng nghĩa với đáp án thì không làm đáp án nhiễu.
        final others = [
          for (final x in lesson.words)
            if (x.word != w.word && x.meaningVi != w.meaningVi) x,
        ]..shuffle(random);
        final toEnglish = i.isEven;
        final options = {
          toEnglish ? w.word : w.meaningVi,
          for (final x in others) toEnglish ? x.word : x.meaningVi,
        }.take(4).toList()..shuffle(random);
        return QuizQuestion(w, toEnglish, options);
      }(),
  ];
}

/// Chỉ giữ chữ và số, viết thường: "Thank you" và "thankyou" là một.
String lettersOf(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// Máy có nghe ra đúng từ trên thẻ không. Đây không phải chấm phát âm.
bool heardMatches(VocabWord w, Iterable<String> heard) {
  final accepted = {lettersOf(w.word), ...w.accept.map(lettersOf)};
  return heard.any((h) => accepted.contains(lettersOf(h)));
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
  final List<VocabLesson> vocabLessons;
  final List<GrammarLevel> grammarLevels;
  final List<IpaGroup> ipaGroups;

  const LearningPath({
    required this.vocabLessons,
    required this.grammarLevels,
    required this.ipaGroups,
  });

  factory LearningPath.fromJson(Map<String, dynamic> json) => LearningPath(
    vocabLessons: (json['vocab_lessons'] as List)
        .map((e) => VocabLesson.fromJson(e as Map<String, dynamic>))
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
