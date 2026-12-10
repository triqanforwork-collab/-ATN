import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/scenario.dart';
import '../models/session.dart';
import 'common_widgets.dart';
import 'feedback_sheet.dart';

/// Tổng kết cuối hội thoại (PRAC-06, UR-17 · UR-18), dùng cho cả 2 chế độ.
///
/// Trả về `true` = về trang chủ, `false` = luyện lại.
class SummaryScreen extends StatefulWidget {
  final MockRepository repository;
  final Scenario scenario;
  final PracticeMode mode;
  final List<Turn> turns;
  final Set<String> completedMilestones;

  const SummaryScreen({
    super.key,
    required this.repository,
    required this.scenario,
    required this.mode,
    required this.turns,
    required this.completedMilestones,
  });

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  late final Future<MockSession> _future = widget.repository.getMockSession();

  void _finish(bool goHome) {
    final repo = widget.repository;
    if (goHome) {
      // Phiên đã lưu: không còn là người mới; demo HOME-02 từ phiên thứ 2.
      repo.levelUpPending = !repo.isNewUser;
      repo.isNewUser = false;
      repo.markPracticedToday();
    }
    Navigator.of(context).pop(goHome);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scenario;
    final textTheme = Theme.of(context).textTheme;
    final simulation = widget.mode == PracticeMode.simulation;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tổng kết'),
        automaticallyImplyLeading: false,
      ),
      body: FutureBuilder<MockSession>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final summary = snapshot.data!.summary;
          final sc = summary.scores;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Text(
                '${s.titleVi} · ${Labels.mode(widget.mode.name)}',
                style: textTheme.bodyMedium,
              ),
              const SectionTitle('Điểm trung bình (0–100)'),
              ValueBar(label: 'Ngữ pháp', value: sc.grammar, max: 100),
              ValueBar(
                label: 'Phù hợp ngữ cảnh',
                value: sc.relevance,
                max: 100,
              ),
              ValueBar(label: 'Từ vựng mục tiêu', value: sc.vocab, max: 100),
              ValueBar(label: 'Độ trôi chảy', value: sc.fluency, max: 100),
              const SectionTitle('3 lỗi lặp lại nhiều nhất'),
              for (final e in summary.topErrors.take(3))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(Labels.errorType(e.type)),
                  subtitle: Text(e.example),
                  trailing: Text(
                    '×${e.count}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              const SectionTitle('Các mốc'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in s.milestones)
                    TagChip(
                      m.descriptionVi,
                      filled: widget.completedMilestones.contains(m.id),
                    ),
                ],
              ),
              const SectionTitle('Câu nên nói lại'),
              for (final r in summary.sentencesToRetry)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CardBox(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.original, style: textTheme.bodyMedium),
                        const SizedBox(height: 4),
                        Text(
                          '→ ${r.suggested}',
                          style: const TextStyle(
                            color: AppColors.primaryGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              // Chế độ mô phỏng không hiện góp ý lúc nói nên cho xem lại ở đây.
              if (simulation && widget.turns.isNotEmpty) ...[
                const SectionTitle('Xem lại từng lượt'),
                for (final t in widget.turns)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Lượt ${t.index} · "${t.userText}"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        showFeedbackSheet(context, turn: t, scenario: s),
                  ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _finish(false),
                      child: const Text('Luyện lại'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _finish(true),
                      child: const Text('Về trang chủ'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
