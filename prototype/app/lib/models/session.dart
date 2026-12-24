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

/// Kết quả phân tích ngữ pháp của một lượt nói.
class GrammarAnalysis {
  final List<GrammarError> errors;

  const GrammarAnalysis({required this.errors});

  factory GrammarAnalysis.fromJson(Map<String, dynamic> json) {
    return GrammarAnalysis(
      errors: (json['errors'] as List)
          .map((item) => GrammarError.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Kết quả đánh giá mức độ phù hợp ngữ cảnh của câu trả lời.
class RelevanceAnalysis {
  final String label;
  final String explanationVi;

  const RelevanceAnalysis({
    required this.label,
    required this.explanationVi,
  });

  factory RelevanceAnalysis.fromJson(Map<String, dynamic> json) {
    return RelevanceAnalysis(
      label: json['label'] as String,
      explanationVi: json['explanation_vi'] as String,
    );
  }
}

/// Kết quả kiểm tra từ vựng mục tiêu đã dùng và chưa dùng.
class VocabAnalysis {
  final List<String> used;
  final List<String> missed;

  const VocabAnalysis({
    required this.used,
    required this.missed,
  });

  factory VocabAnalysis.fromJson(Map<String, dynamic> json) {
    return VocabAnalysis(
      used: List<String>.from(json['used'] as List),
      missed: List<String>.from(json['missed'] as List),
    );
  }
}

/// Chỉ số độ trôi chảy của một lượt nói.
class FluencyAnalysis {
  final int wordsPerMinute;
  final int longPauses;

  const FluencyAnalysis({
    required this.wordsPerMinute,
    required this.longPauses,
  });

  factory FluencyAnalysis.fromJson(Map<String, dynamic> json) {
    return FluencyAnalysis(
      wordsPerMinute: json['words_per_minute'] as int,
      longPauses: json['long_pauses'] as int,
    );
  }
}

/// Toàn bộ kết quả đánh giá 4 tiêu chí cho một lượt nói.
class TurnAnalysis {
  final String status;
  final String positiveNoteVi;
  final GrammarAnalysis grammar;
  final RelevanceAnalysis relevance;
  final VocabAnalysis vocab;
  final FluencyAnalysis fluency;
  final List<String> milestonesCompleted;

  const TurnAnalysis({
    required this.status,
    required this.positiveNoteVi,
    required this.grammar,
    required this.relevance,
    required this.vocab,
    required this.fluency,
    required this.milestonesCompleted,
  });

  factory TurnAnalysis.fromJson(Map<String, dynamic> json) {
    return TurnAnalysis(
      status: json['status'] as String,
      positiveNoteVi: json['positive_note_vi'] as String,
      grammar:
          GrammarAnalysis.fromJson(json['grammar'] as Map<String, dynamic>),
      relevance:
          RelevanceAnalysis.fromJson(json['relevance'] as Map<String, dynamic>),
      vocab: VocabAnalysis.fromJson(json['vocab'] as Map<String, dynamic>),
      fluency:
          FluencyAnalysis.fromJson(json['fluency'] as Map<String, dynamic>),
      milestonesCompleted:
          List<String>.from(json['milestones_completed'] as List),
    );
  }
}

/// Một lượt hội thoại gồm câu của người học, phản hồi AI và kết quả chấm.
class Turn {
  final int index;
  final String userText;
  final String aiReply;
  final TurnAnalysis analysis;

  const Turn({
    required this.index,
    required this.userText,
    required this.aiReply,
    required this.analysis,
  });

  factory Turn.fromJson(Map<String, dynamic> json) {
    return Turn(
      index: json['index'] as int,
      userText: json['user_text'] as String,
      aiReply: json['ai_reply'] as String,
      analysis:
          TurnAnalysis.fromJson(json['analysis'] as Map<String, dynamic>),
    );
  }
}

/// Điểm trung bình 4 tiêu chí ở màn tổng kết (thang 0–100).
class SummaryScores {
  final int grammar;
  final int relevance;
  final int vocab;
  final int fluency;

  const SummaryScores({
    required this.grammar,
    required this.relevance,
    required this.vocab,
    required this.fluency,
  });

  /// Điểm trung bình 4 tiêu chí, làm tròn xuống.
  int get average => (grammar + relevance + vocab + fluency) ~/ 4;

  factory SummaryScores.fromJson(Map<String, dynamic> json) {
    return SummaryScores(
      grammar: json['grammar'] as int,
      relevance: json['relevance'] as int,
      vocab: json['vocab'] as int,
      fluency: json['fluency'] as int,
    );
  }
}

/// Một loại lỗi lặp lại nhiều trong phiên hội thoại.
class TopError {
  final String type;
  final int count;
  final String example;

  const TopError({
    required this.type,
    required this.count,
    required this.example,
  });

  factory TopError.fromJson(Map<String, dynamic> json) {
    return TopError(
      type: json['type'] as String,
      count: json['count'] as int,
      example: json['example'] as String,
    );
  }
}

/// Cặp câu gốc và câu gợi ý nên nói lại ở phần tổng kết.
class SentenceRetry {
  final String original;
  final String suggested;

  const SentenceRetry({
    required this.original,
    required this.suggested,
  });

  factory SentenceRetry.fromJson(Map<String, dynamic> json) {
    return SentenceRetry(
      original: json['original'] as String,
      suggested: json['suggested'] as String,
    );
  }
}

/// Tổng kết sau khi kết thúc phiên hội thoại.
class SessionSummary {
  final SummaryScores scores;
  final List<TopError> topErrors;
  final List<String> milestonesCompleted;
  final List<SentenceRetry> sentencesToRetry;
  final String overallCommentVi;

  const SessionSummary({
    required this.scores,
    required this.topErrors,
    required this.milestonesCompleted,
    required this.sentencesToRetry,
    required this.overallCommentVi,
  });

  factory SessionSummary.fromJson(Map<String, dynamic> json) {
    return SessionSummary(
      scores: SummaryScores.fromJson(json['scores'] as Map<String, dynamic>),
      topErrors: (json['top_errors'] as List)
          .map((item) => TopError.fromJson(item as Map<String, dynamic>))
          .toList(),
      milestonesCompleted:
          List<String>.from(json['milestones_completed'] as List),
      sentencesToRetry: (json['sentences_to_retry'] as List)
          .map((item) => SentenceRetry.fromJson(item as Map<String, dynamic>))
          .toList(),
      overallCommentVi: json['overall_comment_vi'] as String,
    );
  }
}

/// Toàn bộ dữ liệu một phiên hội thoại mẫu.
class MockSession {
  final String scenarioId;
  final List<Turn> turns;
  final SessionSummary summary;

  const MockSession({
    required this.scenarioId,
    required this.turns,
    required this.summary,
  });

  factory MockSession.fromJson(Map<String, dynamic> json) {
    return MockSession(
      scenarioId: json['scenario_id'] as String,
      turns: (json['turns'] as List)
          .map((item) => Turn.fromJson(item as Map<String, dynamic>))
          .toList(),
      summary: SessionSummary.fromJson(json['summary'] as Map<String, dynamic>),
    );
  }
}
