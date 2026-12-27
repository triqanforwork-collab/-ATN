import 'package:flutter/foundation.dart';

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

/// Dữ liệu mẫu của trang cấu hình mô hình (UR-25). Trang này chưa có trong
/// menu: PB-46 nối nó với máy chủ rồi bỏ lớp này.
class AdminStore extends ChangeNotifier {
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
}
