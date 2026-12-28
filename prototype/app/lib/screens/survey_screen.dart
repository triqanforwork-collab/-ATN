import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/api.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/user_profile.dart';
import 'common_widgets.dart';
import 'consent_screen.dart';
import 'main_shell.dart';

/// Khảo sát đầu vào 5 bước (ONB-01 → ONB-05, UR-07).
///
/// Một widget giữ cả 5 bước, [_step] cho biết đang ở bước nào; như vậy
/// câu trả lời các bước nằm chung một State, không phải truyền qua lại. Làm lại
/// từ Cài đặt thì chọn sẵn câu trả lời lần trước.
class SurveyScreen extends StatefulWidget {
  final MockRepository repository;

  const SurveyScreen({super.key, required this.repository});

  @override
  State<SurveyScreen> createState() => _SurveyScreenState();
}

class _SurveyScreenState extends State<SurveyScreen> {
  static const _levels = {
    'A2': 'Giao tiếp cơ bản: chào hỏi, hỏi đường, gọi món.',
    'B1': 'Nói về công việc, du lịch, kể lại sự việc.',
    'B2': 'Thảo luận, nêu quan điểm khá trôi chảy.',
  };
  static const _goalHints = {
    'travel': 'Nhà hàng, khách sạn, sân bay, hỏi đường.',
    'interview': 'Giới thiệu bản thân, trả lời câu hỏi tuyển dụng.',
    'work': 'Họp, trao đổi với đồng nghiệp, gọi điện.',
  };
  static const _fields = [
    'Công nghệ thông tin',
    'Kinh doanh',
    'Y tế',
    'Giáo dục',
    'Du lịch – khách sạn',
  ];
  static const _minutes = [5, 10, 15, 30];
  static const _weaknesses = {
    'tense': 'Thì động từ',
    'article': 'Mạo từ',
    'preposition': 'Giới từ',
    'sva': 'Hòa hợp chủ ngữ – động từ',
    'word_order': 'Trật tự từ',
    'vocab': 'Thiếu từ vựng',
    'fluency': 'Nói chưa trôi chảy',
  };

  int _step = 0;
  bool _saving = false;
  String? _error;

  /// Câu trả lời lần trước; null là lần đầu làm khảo sát.
  late final SurveyResult? _last = widget.repository.savedSession?.survey;
  late String? _level = _last?.level;
  late String? _goal = _last?.goal;
  late final _fieldController = TextEditingController(text: _last?.field);
  late int? _minutesPerDay = _last?.minutesPerDay;
  late final Set<String> _selectedWeaknesses = {...?_last?.selfWeaknesses};

  @override
  void dispose() {
    _fieldController.dispose();
    super.dispose();
  }

  bool get _canContinue => switch (_step) {
    0 => _level != null,
    1 => _goal != null,
    2 => true,
    3 => _minutesPerDay != null,
    _ => _selectedWeaknesses.isNotEmpty,
  };

  Future<void> _next() async {
    if (_step < 4) {
      setState(() => _step++);
      return;
    }
    final repo = widget.repository;
    final nav = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await repo.saveSurvey(
        SurveyResult(
          level: _level!,
          goal: _goal!,
          field: _fieldController.text.trim(),
          minutesPerDay: _minutesPerDay!,
          selfWeaknesses: _selectedWeaknesses.toList(),
        ),
      );
    } on ApiException catch (e) {
      // Máy chủ chưa lưu được thì ở lại bước này, các lựa chọn vẫn còn.
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
      return;
    }
    // Lần đầu làm khảo sát mới là người mới; làm lại từ Cài đặt thì giữ lịch sử.
    final firstTime = _last == null;
    if (firstTime) await repo.resetLearning();
    // Đồng ý xử lý dữ liệu chỉ hỏi một lần, ngay sau khảo sát lần đầu. Chọn
    // "Để sau" thì vẫn vào trang chủ; khi bấm luyện sẽ hỏi lại, vì chưa đồng ý
    // thì không được gửi giọng nói đi (UR-05).
    if (firstTime && !repo.consentGiven) {
      await nav.push<bool>(
        MaterialPageRoute(builder: (_) => ConsentScreen(repository: repo)),
      );
    }
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => MainShell(repository: repo)),
      (_) => false,
    );
  }

  void _back() {
    if (_step > 0) setState(() => _step--);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (title, hint, body) = _stepContent();

    // Nút quay lại của máy lùi một bước như mũi tên trên màn hình. Ở bước đầu
    // mới rời khảo sát.
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: _screen(textTheme, title, hint, body),
    );
  }

  Widget _screen(TextTheme textTheme, String title, String hint, Widget body) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Khảo sát đầu vào'),
        leading: _step > 0
            ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _back)
            : null,
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 5 vạch, mỗi bước một vạch: thấy ngay còn bao nhiêu bước.
                  Row(
                    children: [
                      for (var i = 0; i < 5; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            height: 6,
                            decoration: BoxDecoration(
                              color: i <= _step
                                  ? AppColors.primaryGreen
                                  : AppColors.lightMint,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Bước ${_step + 1}/5', style: textTheme.labelMedium),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(title, style: textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text(hint, style: textTheme.bodyMedium),
                  const SizedBox(height: 18),
                  // Các lựa chọn gom trong một khối nền mint như các màn khác.
                  SectionGroup(
                    // Thẻ lựa chọn ở hai bước đầu đã tự cách dưới 8.
                    padding: EdgeInsets.fromLTRB(10, 10, 10, _step < 2 ? 2 : 10),
                    children: [body],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                children: [
                  // Chữ nằm trên nút chứ không dùng SnackBar: SnackBar che mất nút
                  // cần bấm lại.
                  if (_error case final error?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        error,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.errorRed,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: _canContinue && !_saving ? _next : null,
                    child: Text(_step == 4 ? 'Hoàn thành' : 'Tiếp tục'),
                  ),
                  if (_step == 2)
                    TextButton(
                      onPressed: () {
                        _fieldController.clear();
                        _next();
                      },
                      child: const Text('Bỏ qua'),
                    )
                  else if (_step > 0)
                    TextButton(onPressed: _back, child: const Text('Quay lại')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tiêu đề, dòng gợi ý và phần nội dung của bước hiện tại.
  (String, String, Widget) _stepContent() {
    switch (_step) {
      case 0:
        return (
          'Trình độ tiếng Anh của bạn?',
          'Chọn mức gần đúng nhất, có thể đổi sau.',
          Column(
            children: [
              for (final e in _levels.entries)
                OptionCard(
                  title: e.key,
                  subtitle: e.value,
                  selected: _level == e.key,
                  onTap: () => setState(() => _level = e.key),
                ),
            ],
          ),
        );
      case 1:
        return (
          'Mục tiêu chính của bạn?',
          'Chọn một mục tiêu, có thể đổi trong Hồ sơ.',
          Column(
            children: [
              for (final e in _goalHints.entries)
                OptionCard(
                  title: Labels.goal(e.key),
                  subtitle: e.value,
                  selected: _goal == e.key,
                  onTap: () => setState(() => _goal = e.key),
                ),
            ],
          ),
        );
      case 2:
        return (
          'Bạn làm việc hoặc học ở lĩnh vực nào?',
          'Giúp WeeSay chọn từ vựng gần với bạn. Có thể bỏ qua.',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _fieldController,
                maxLength: 100, // bằng giới hạn của máy chủ
                decoration: const InputDecoration(
                  hintText: 'Ví dụ: Công nghệ thông tin',
                  counterText: '',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in _fields)
                    TagChip(
                      f,
                      filled: _fieldController.text == f,
                      onTap: () => setState(() => _fieldController.text = f),
                    ),
                ],
              ),
            ],
          ),
        );
      case 3:
        return (
          'Mỗi ngày bạn muốn luyện bao lâu?',
          'WeeSay dùng để gợi ý độ dài bài luyện.',
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.4,
            children: [
              for (final m in _minutes)
                _MinuteTile(
                  label: '$m phút',
                  selected: _minutesPerDay == m,
                  onTap: () => setState(() => _minutesPerDay = m),
                ),
            ],
          ),
        );
      default:
        return (
          'Bạn thấy mình hay gặp khó ở đâu?',
          'Chọn nhiều mục. WeeSay ưu tiên tình huống luyện đúng điểm này.',
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in _weaknesses.entries)
                TagChip(
                  e.value,
                  filled: _selectedWeaknesses.contains(e.key),
                  onTap: () => setState(() {
                    if (!_selectedWeaknesses.remove(e.key)) {
                      _selectedWeaknesses.add(e.key);
                    }
                  }),
                ),
            ],
          ),
        );
    }
  }
}

class _MinuteTile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MinuteTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.lightMint : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? AppColors.primaryGreen : AppColors.border,
          width: selected ? 1.8 : 1.3,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Center(
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
      ),
    );
  }
}
