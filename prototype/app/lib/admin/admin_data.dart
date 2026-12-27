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

/// Số liệu tổng hợp từ bảng `llm_calls` cho một mô hình trong kỳ xem.
class LlmStats {
  final String modelId;
  final int calls;
  final int p50Ms;
  final int p95Ms;
  final int errors;
  final int timeouts;
  final int invalidJson;
  final int tokensIn;
  final int tokensOut;
  final double costUsd;

  const LlmStats({
    required this.modelId,
    required this.calls,
    required this.p50Ms,
    required this.p95Ms,
    required this.errors,
    required this.timeouts,
    required this.invalidJson,
    required this.tokensIn,
    required this.tokensOut,
    required this.costUsd,
  });

  double get errorRate => calls == 0 ? 0 : (errors + timeouts) / calls;

  /// Chi phí cho 1.000 lượt (mỗi lượt gọi 2 lần: nhập vai + phân tích).
  double get costPer1000Turns => calls == 0 ? 0 : costUsd / calls * 2000;
}

/// Một dòng của bảng `llm_calls` (dùng cho bảng gần đây và xuất CSV).
class LlmCall {
  final DateTime at;
  final String modelId;
  final String kind; // roleplay | analysis
  final int latencyMs;
  final int tokensIn;
  final int tokensOut;
  final double costUsd;
  final String status; // ok | retry | timeout | invalid_json

  const LlmCall({
    required this.at,
    required this.modelId,
    required this.kind,
    required this.latencyMs,
    required this.tokensIn,
    required this.tokensOut,
    required this.costUsd,
    required this.status,
  });
}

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

  // --- Theo dõi AI (UR-24) ---
  final stats = const [
    LlmStats(
      modelId: 'gemini-3.5-flash-lite',
      calls: 6240,
      p50Ms: 820,
      p95Ms: 1940,
      errors: 31,
      timeouts: 12,
      invalidJson: 9,
      tokensIn: 5120000,
      tokensOut: 1180000,
      costUsd: 4.86,
    ),
    LlmStats(
      modelId: 'gpt-6-luna',
      calls: 410,
      p50Ms: 1130,
      p95Ms: 2680,
      errors: 4,
      timeouts: 3,
      invalidJson: 1,
      tokensIn: 338000,
      tokensOut: 81000,
      costUsd: 0.61,
    ),
    LlmStats(
      modelId: 'claude-haiku-5-5',
      calls: 386,
      p50Ms: 990,
      p95Ms: 2310,
      errors: 2,
      timeouts: 1,
      invalidJson: 0,
      tokensIn: 321000,
      tokensOut: 77000,
      costUsd: 0.74,
    ),
  ];

  final recentCalls = _mockCalls();

  /// Nội dung tệp CSV xuất từ `llm_calls`.
  String callsCsv() {
    final b = StringBuffer(
      'thoi_gian,mo_hinh,loai,do_tre_ms,token_vao,token_ra,chi_phi_usd,trang_thai\n',
    );
    for (final c in recentCalls) {
      b.writeln(
        '${c.at.toIso8601String()},${c.modelId},${c.kind},${c.latencyMs},'
        '${c.tokensIn},${c.tokensOut},${c.costUsd.toStringAsFixed(5)},${c.status}',
      );
    }
    return b.toString();
  }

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

List<LlmCall> _mockCalls() {
  const models = [
    'gemini-3.5-flash-lite',
    'gemini-3.5-flash-lite',
    'gemini-3.5-flash-lite',
    'claude-haiku-5-5',
    'gemini-3.5-flash-lite',
    'gpt-6-luna',
  ];
  const statuses = ['ok', 'ok', 'ok', 'ok', 'retry', 'ok', 'ok', 'timeout'];
  final base = DateTime(2026, 12, 11, 15, 42);
  return [
    for (var i = 0; i < 24; i++)
      LlmCall(
        at: base.subtract(Duration(minutes: i * 6 + (i % 3))),
        modelId: models[i % models.length],
        kind: i.isEven ? 'roleplay' : 'analysis',
        latencyMs: statuses[i % 8] == 'timeout'
            ? 12000
            : 640 + (i * 137) % 1500,
        tokensIn: i.isEven ? 620 + i * 11 : 1180 + i * 17,
        tokensOut: i.isEven ? 48 + i % 30 : 260 + i * 3,
        costUsd: i.isEven ? 0.00011 + i * 0.000002 : 0.00034 + i * 0.000004,
        status: statuses[i % 8],
      ),
  ];
}
