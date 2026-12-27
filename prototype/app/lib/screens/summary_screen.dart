import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/scenario.dart';
import '../models/session.dart';
import '../models/user_profile.dart';
import 'common_widgets.dart';
import 'feedback_sheet.dart';

/// Tổng kết cuối hội thoại (PRAC-06, UR-17 · UR-18), dùng cho cả 2 chế độ.
///
/// Trả về `true` = về trang chủ, `false` = luyện lại. Mở lại phiên cũ từ Lịch sử
/// (UR-19) thì truyền [past]: chỉ xem, có nút quay lại thay cho hai nút dưới.
class SummaryScreen extends StatefulWidget {
  final MockRepository repository;
  final Scenario scenario;
  final PracticeMode mode;
  final List<Turn> turns;
  final Set<String> completedMilestones;
  final SessionHistoryItem? past;

  const SummaryScreen({
    super.key,
    required this.repository,
    required this.scenario,
    required this.mode,
    required this.turns,
    required this.completedMilestones,
    this.past,
  });

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  late final Future<SessionSummary> _future = _loadSummary();

  Future<SessionSummary> _loadSummary() async => widget.past!.summary;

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
    final past = widget.past;
    final modeLabel = Labels.mode(widget.mode.name);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tổng kết'),
        automaticallyImplyLeading: past != null,
      ),
      bottomNavigationBar: past != null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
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
            ),
      body: FutureBuilder<SessionSummary>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final summary = snapshot.data!;
          final sc = summary.scores;
          final done = s.milestones
              .where((m) => widget.completedMilestones.contains(m.id))
              .length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              HeroCard(
                eyebrow: past == null
                    ? modeLabel
                    : '${Labels.date(past.date)} · $modeLabel',
                title: 'Điểm trung bình ${sc.average}/100',
                body:
                    '${s.titleVi} · hoàn thành $done/${s.milestones.length} mốc',
                extra: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(
                    children: [
                      ValueBar(
                        label: 'Ngữ pháp',
                        value: sc.grammar,
                        max: 100,
                        trackColor: AppColors.white,
                      ),
                      ValueBar(
                        label: 'Phù hợp ngữ cảnh',
                        value: sc.relevance,
                        max: 100,
                        trackColor: AppColors.white,
                      ),
                      ValueBar(
                        label: 'Từ vựng mục tiêu',
                        value: sc.vocab,
                        max: 100,
                        trackColor: AppColors.white,
                      ),
                      ValueBar(
                        label: 'Độ trôi chảy',
                        value: sc.fluency,
                        max: 100,
                        trackColor: AppColors.white,
                      ),
                    ],
                  ),
                ),
              ),
              if (summary.topErrors.isNotEmpty)
                SectionGroup(
                  // Tối đa 3 lỗi; tiêu đề không ghi cứng số vì phiên có thể ít hơn.
                  title: 'Lỗi lặp lại nhiều nhất',
                  children: [
                    for (final e in summary.topErrors.take(3))
                      GroupTile(
                        icon: Icons.error_outline,
                        iconColor: AppColors.feedbackAmber,
                        title: Labels.errorType(e.type),
                        subtitle: e.example,
                        trailing: Text(
                          '×${e.count}',
                          style: textTheme.titleMedium,
                        ),
                      ),
                  ],
                ),
              SectionGroup(
                title: 'Các mốc',
                children: [
                  for (final m in s.milestones)
                    GroupTile(
                      icon: widget.completedMilestones.contains(m.id)
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      iconColor: widget.completedMilestones.contains(m.id)
                          ? AppColors.primaryGreen
                          : AppColors.textMuted,
                      title: m.descriptionVi,
                      subtitle: widget.completedMilestones.contains(m.id)
                          ? 'Đã hoàn thành'
                          : 'Chưa đạt',
                    ),
                ],
              ),
              SectionGroup(
                title: 'Câu nên nói lại',
                children: [
                  for (final r in summary.sentencesToRetry)
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.original, style: textTheme.bodyMedium),
                          const SizedBox(height: 4),
                          Text(
                            '→ ${r.suggested}',
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.primaryGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              // Chế độ mô phỏng không hiện góp ý lúc nói nên cho xem lại ở đây.
              if (simulation && widget.turns.isNotEmpty)
                SectionGroup(
                  title: 'Xem lại từng lượt',
                  children: [
                    for (final (i, t) in widget.turns.indexed)
                      GroupTile(
                        icon: Icons.record_voice_over_outlined,
                        title: 'Lượt ${i + 1}',
                        subtitle: '"${t.userText}"',
                        onTap: () => showFeedbackSheet(
                          context,
                          turn: t,
                          targetVocab: s.targetVocab,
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
