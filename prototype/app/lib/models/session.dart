import 'scenario.dart';

/// Một lỗi ngữ pháp phát hiện trong lượt nói của người học.
class GrammarError {
  final String span;
  final String correction;
  final String type;
  final String explanationVi;

  const GrammarError({
    required this.span,
    required this.correction,
    required this.type,
    required this.explanationVi,
  });

  factory GrammarError.fromJson(Map<String, dynamic> json) {
    return GrammarError(
      span: json['span'] as String,
      correction: json['correction'] as String,
      type: json['type'] as String,
      explanationVi: json['explanation_vi'] as String,
    );
  }
}

/// Góp ý 4 tiêu chí của một lượt nói (`GET /turns/{id}/feedback`).
class TurnFeedback {
  /// Chấm xanh; false là chấm vàng, có điều cần góp ý (FR-FB-01).
  final bool ok;
  final String praiseVi;

  /// Tối đa 3 lỗi, lỗi làm sai nghĩa đứng trước. Máy chủ đã xếp sẵn.
  final List<GrammarError> errors;

  /// Mã nhãn: relevant, partially_relevant, off_topic.
  final String relevance;
  final String relevanceReasonVi;

  /// Từ mục tiêu dùng trong câu này.
  final List<String> usedVocab;

  /// Từ mục tiêu chưa dùng lần nào từ đầu phiên tới câu này.
  final List<String> unusedVocab;

  /// null khi câu quá ngắn để đo tốc độ.
  final ({int wordsPerMinute, int longPauses})? fluency;
  final List<String> milestonesReached;

  const TurnFeedback({
    required this.ok,
    required this.praiseVi,
    required this.errors,
    required this.relevance,
    required this.relevanceReasonVi,
    required this.usedVocab,
    required this.unusedVocab,
    required this.fluency,
    required this.milestonesReached,
  });

  factory TurnFeedback.fromJson(Map<String, dynamic> json) {
    final relevance = json['relevance'] as Map<String, dynamic>;
    final vocab = json['vocab'] as Map<String, dynamic>;
    final fluency = json['fluency'] as Map<String, dynamic>?;
    return TurnFeedback(
      ok: json['status'] == 'green',
      praiseVi: json['praise_vi'] as String,
      errors: [
        for (final e in json['errors'] as List)
          GrammarError.fromJson(e as Map<String, dynamic>),
      ],
      relevance: relevance['label'] as String,
      relevanceReasonVi: relevance['reason_vi'] as String,
      usedVocab: List<String>.from(vocab['used'] as List),
      unusedVocab: List<String>.from(vocab['unused'] as List),
      fluency: fluency == null
          ? null
          : (
              wordsPerMinute: fluency['words_per_minute'] as int,
              longPauses: fluency['long_pauses'] as int,
            ),
      milestonesReached: List<String>.from(json['milestones_reached'] as List),
    );
  }
}

/// Một lượt nói (`POST /sessions/{id}/turns`).
class Turn {
  final int id;
  final String userText;

  /// null khi AI chưa trả lời được, gửi lại thì có.
  String? aiReply;

  /// null khi AI còn đang chấm hoặc không chấm được.
  TurnFeedback? feedback;

  Turn({required this.id, required this.userText, this.aiReply, this.feedback});

  factory Turn.fromJson(Map<String, dynamic> json) {
    final feedback = json['feedback'] as Map<String, dynamic>?;
    return Turn(
      id: json['turn_id'] as int,
      userText: json['transcript'] as String,
      aiReply: json['ai_reply'] as String?,
      feedback: feedback == null ? null : TurnFeedback.fromJson(feedback),
    );
  }
}

/// Điểm 0–100 của một phiên. null là không có gì để chấm (AI không chấm được
/// lượt nào, câu nào cũng quá ngắn để đo tốc độ), không phải 0 điểm.
class SummaryScores {
  /// Trung bình các tiêu chí có điểm, máy chủ tính sẵn.
  final int? overall;
  final int? grammar;
  final int? relevance;
  final int? vocab;
  final int? fluency;

  SummaryScores.fromJson(Map<String, dynamic> json)
    : overall = json['overall'] as int?,
      grammar = json['grammar'] as int?,
      relevance = json['relevance'] as int?,
      vocab = json['vocab'] as int?,
      fluency = json['fluency'] as int?;
}

/// Một loại lỗi lặp lại nhiều trong phiên hội thoại.
class TopError {
  final String type;
  final int count;
  final String example;

  TopError.fromJson(Map<String, dynamic> json)
    : type = json['type'] as String,
      count = json['count'] as int,
      example = json['example'] as String;
}

/// Cặp câu gốc và câu gợi ý nên nói lại ở phần tổng kết.
class SentenceRetry {
  final String original;
  final String suggested;

  SentenceRetry.fromJson(Map<String, dynamic> json)
    : original = json['original'] as String,
      suggested = json['suggested'] as String;
}

/// Tổng kết một phiên đã kết thúc (`POST /sessions/{id}/end` và
/// `GET /sessions/{id}` trả về cùng một dạng).
class SessionSummary {
  final PracticeMode mode;
  final DateTime endedAt;

  /// Tình huống lúc bắt đầu phiên, không phải bản đang có trên danh sách.
  final Scenario scenario;
  final SummaryScores scores;
  final List<TopError> topErrors;
  final Set<String> milestonesCompleted;
  final List<SentenceRetry> sentencesToRetry;
  final List<Turn> turns;

  SessionSummary.fromJson(Map<String, dynamic> json)
    : mode = PracticeMode.values.byName(json['mode'] as String),
      endedAt = DateTime.parse(json['ended_at'] as String).toLocal(),
      scenario = Scenario.fromJson(json['scenario'] as Map<String, dynamic>),
      scores = SummaryScores.fromJson(json['scores'] as Map<String, dynamic>),
      topErrors = _list(json['top_errors'], TopError.fromJson),
      milestonesCompleted = Set.from(json['milestones_completed'] as List),
      sentencesToRetry = _list(
        json['sentences_to_retry'],
        SentenceRetry.fromJson,
      ),
      turns = _list(json['turns'], Turn.fromJson);
}

/// Một dòng trong lịch sử (`GET /sessions`).
class SessionItem {
  final int id;
  final String titleVi;
  final PracticeMode mode;
  final DateTime endedAt;
  final int? score;

  SessionItem.fromJson(Map<String, dynamic> json)
    : id = json['session_id'] as int,
      titleVi = json['title_vi'] as String,
      mode = PracticeMode.values.byName(json['mode'] as String),
      endedAt = DateTime.parse(json['ended_at'] as String).toLocal(),
      score = json['score'] as int?;
}

List<T> _list<T>(Object? json, T Function(Map<String, dynamic>) read) => [
  for (final item in json as List) read(item as Map<String, dynamic>),
];
