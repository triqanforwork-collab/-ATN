import 'package:flutter/foundation.dart';

/// Dữ liệu mock và trạng thái của web quản trị (UR-20..UR-26).
///
/// Mọi con số ở đây là giả lập để dựng giao diện. Khi có backend, các hàm
/// đọc/ghi trong [AdminStore] đổi sang gọi API `/admin/...`; giao diện giữ
/// nguyên.

/// Mô hình LLM gọi qua lớp trung gian `analyze()`.
class LlmModel {
  final String id;
  final String name;
  final String provider;
  const LlmModel(this.id, this.name, this.provider);
}

const llmModels = [
  LlmModel('gemini-3.5-flash-lite', 'Gemini 3.5 Flash-Lite', 'Google'),
  LlmModel('gpt-6-luna', 'GPT-6 Luna', 'OpenAI'),
  LlmModel('claude-haiku-5-5', 'Claude Haiku 5.5', 'Anthropic'),
];

/// Mô hình chưa có trong bảng thì tên là chính mã của nó.
LlmModel modelById(String id) =>
    llmModels.firstWhere((m) => m.id == id, orElse: () => LlmModel(id, id, ''));

class PromptVersion {
  final int version;
  final String content;
  final DateTime createdAt;
  final String note;

  const PromptVersion({
    required this.version,
    required this.content,
    required this.createdAt,
    required this.note,
  });
}

/// Trạng thái dùng chung giữa các trang quản trị (sửa ở trang này, trang khác
/// thấy ngay). ponytail: giữ trong bộ nhớ, tải lại trang là mất; backend lưu
/// thật ở sprint 8.
class AdminStore extends ChangeNotifier {
  /// Hôm nay cố định để số liệu mock không đổi theo ngày chạy demo.
  static final today = DateTime(2026, 12, 11);

  // --- Cấu hình mô hình (UR-25) ---
  String primaryModel = 'gemini-3.5-flash-lite';
  List<String> fallbackOrder = ['claude-haiku-5-5', 'gpt-6-luna'];
  int timeoutSeconds = 12;
  static const maxRetries = 2; // AGENTS.md: thử lại tối đa 2 lần, cố định.
  double temperature = 0.2;

  void saveModelConfig({
    required String primary,
    required List<String> fallback,
    required int timeout,
    required double temp,
  }) {
    primaryModel = primary;
    fallbackOrder = fallback;
    timeoutSeconds = timeout;
    temperature = temp;
    notifyListeners();
  }

  // --- Prompt (UR-26) ---
  final prompts = <String, List<PromptVersion>>{
    'roleplay': [
      PromptVersion(
        version: 1,
        createdAt: DateTime(2026, 12, 2),
        note: 'Bản đầu',
        content: _roleplayV1,
      ),
      PromptVersion(
        version: 2,
        createdAt: DateTime(2026, 12, 8),
        note: 'Thêm luật hỏi lại khi lạc đề',
        content: _roleplayV1.replaceFirst(
          '- Move',
          '- If the learner is off-topic or unclear, ask "Sorry, do you '
              'mean...?" and steer back.\n- Move',
        ),
      ),
    ],
    'analysis': [
      PromptVersion(
        version: 1,
        createdAt: DateTime(2026, 12, 3),
        note: 'Bản đầu, zero-shot',
        content: _analysisV1,
      ),
    ],
  };
  final activePrompt = <String, int>{'roleplay': 2, 'analysis': 1};

  void addPromptVersion(String kind, String content, String note) {
    final list = prompts[kind]!;
    list.add(
      PromptVersion(
        version: list.last.version + 1,
        content: content,
        createdAt: today,
        note: note,
      ),
    );
    notifyListeners();
  }

  void activatePrompt(String kind, int version) {
    activePrompt[kind] = version;
    notifyListeners();
  }
}

const _roleplayV1 =
    '''You are {ai_role} in this scenario: {scenario_description}.
The learner plays {user_role}. Their level is {level}.

Rules:
- Stay in character. Reply in 1-3 short sentences of natural spoken English.
- Never correct the learner's mistakes; another component does that.
- Do not invent facts outside the scenario.
- Move the conversation toward the next milestone: {next_milestone}.

<conversation>
{history}
</conversation>''';

const _analysisV1 = '''You assess one spoken turn of an English learner.
Scenario: {scenario_description}. Target vocabulary: {target_vocab}.
Previous AI line: {ai_line}

Return JSON matching the schema:
- grammar.errors: minimal corrections only; type in
  [tense, article, sva, preposition, word_order, word_form, plural, other];
  explanation_vi: short explanation in Vietnamese.
- relevance.label: relevant | partially_relevant | off_topic.
- vocab.used / vocab.missed from the target list (lemma match).
Ignore spelling, capitalisation and punctuation. Natural spoken fragments are
correct. Report at most 3 errors, meaning-changing errors first.

<learner_turn>
{transcript}
</learner_turn>''';
