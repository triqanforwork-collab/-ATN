import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/api.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/session.dart';
import 'common_widgets.dart';
import 'feedback_sheet.dart';

/// Tổng kết cuối hội thoại (PRAC-06, UR-17 · UR-18), dùng cho cả 2 chế độ.
///
/// Mở màn này là kết thúc phiên trên máy chủ. Trả về `true` = về trang chủ,
/// `false` = luyện lại. Mở phiên cũ từ Lịch sử (UR-19) thì đặt [past]: chỉ xem,
/// có nút quay lại thay cho hai nút dưới.
class SummaryScreen extends StatefulWidget {
  final MockRepository repository;
  final int sessionId;
  final bool past;

  const SummaryScreen({
    super.key,
    required this.repository,
    required this.sessionId,
    this.past = false,
  });

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  late Future<SessionSummary?> _future = _load();

  /// null là phiên chưa có câu nói nào (câu duy nhất chưa kịp lưu).
  Future<SessionSummary?> _load() async {
    final repo = widget.repository;
    if (widget.past) return repo.getSession(widget.sessionId);
    final summary = await repo.endSession(widget.sessionId);
    if (summary != null) await repo.markPracticedToday();
    return summary;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tổng kết'),
        automaticallyImplyLeading: widget.past,
      ),
      bottomNavigationBar: widget.past
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Luyện lại'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Về trang chủ'),
                    ),
                  ),
                ],
              ),
            ),
      body: FutureBuilder<SessionSummary?>(
        future: _future,
        builder: (context, snapshot) => switch (snapshot) {
          AsyncSnapshot(connectionState: != ConnectionState.done) =>
            const _Waiting(),
          AsyncSnapshot(:final error?) => Center(
            child: EmptyState(
              title: 'Chưa lấy được tổng kết',
              message: error is ApiException
                  ? error.message
                  : 'Bạn thử lại sau nhé.',
              actionLabel: 'Thử lại',
              onAction: () => setState(() {
                _future = _load();
              }),
            ),
          ),
          AsyncSnapshot(:final data?) => _content(context, data),
          _ => const Center(
            child: EmptyState(
              title: 'Chưa có gì để tổng kết',
              message: 'Phiên này chưa có câu nói nào được lưu.',
            ),
          ),
        },
      ),
    );
  }

  Widget _content(BuildContext context, SessionSummary summary) {
    final textTheme = Theme.of(context).textTheme;
    final scenario = summary.scenario;
    final scores = summary.scores;
    final done = summary.milestonesCompleted;
    final ungraded = summary.turns.where((t) => t.feedback == null).length;
    final modeLabel = Labels.mode(summary.mode.name);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      children: [
        HeroCard(
          eyebrow: widget.past
              ? '${Labels.day(summary.endedAt)} · $modeLabel'
              : modeLabel,
          title: scores.overall == null
              ? 'Chưa có điểm'
              : 'Điểm trung bình ${scores.overall}/100',
          body:
              '${scenario.titleVi} · hoàn thành '
              '${done.length}/${scenario.milestones.length} mốc',
          extra: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              children: [
                for (final (label, value) in [
                  ('Ngữ pháp', scores.grammar),
                  ('Phù hợp ngữ cảnh', scores.relevance),
                  ('Từ vựng mục tiêu', scores.vocab),
                  ('Độ trôi chảy', scores.fluency),
                ])
                  ValueBar(
                    label: label,
                    value: value,
                    max: 100,
                    trackColor: AppColors.white,
                  ),
                if (ungraded > 0)
                  Text(
                    'WeeSay chưa chấm được $ungraded/${summary.turns.length} '
                    'câu nên điểm không tính các câu đó.',
                    style: textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
        if (summary.topErrors.isNotEmpty)
          SectionGroup(
            title: 'Lỗi lặp lại nhiều nhất',
            children: [
              for (final e in summary.topErrors)
                GroupTile(
                  icon: Icons.error_outline,
                  iconColor: AppColors.feedbackAmber,
                  title: Labels.errorType(e.type),
                  subtitle: e.example,
                  trailing: Text('×${e.count}', style: textTheme.titleMedium),
                ),
            ],
          ),
        SectionGroup(
          title: 'Các mốc',
          children: [
            for (final m in scenario.milestones)
              GroupTile(
                icon: done.contains(m.id)
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                iconColor: done.contains(m.id)
                    ? AppColors.primaryGreen
                    : AppColors.textMuted,
                title: m.descriptionVi,
                subtitle: done.contains(m.id) ? 'Đã hoàn thành' : 'Chưa đạt',
              ),
          ],
        ),
        if (summary.sentencesToRetry.isNotEmpty)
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
        // Chế độ mô phỏng không hiện góp ý lúc nói nên phải xem được ở đây; chế
        // độ luyện tập cũng hiện, để đối chiếu điểm và xem lại phiên cũ.
        SectionGroup(
          title: 'Xem lại từng lượt',
          children: [
            for (final (i, t) in summary.turns.indexed)
              _turnTile(context, i + 1, t, scenario.targetVocab),
          ],
        ),
      ],
    );
  }

  Widget _turnTile(BuildContext context, int no, Turn t, List<String> vocab) {
    final (icon, color, status) = switch (t.feedback?.ok) {
      true => (Icons.check_circle, AppColors.primaryGreen, 'ổn'),
      false => (Icons.error, AppColors.feedbackAmber, 'có góp ý'),
      null => (Icons.help_outline, AppColors.textMuted, 'chưa chấm được'),
    };
    return GroupTile(
      icon: icon,
      iconColor: color,
      title: 'Lượt $no · $status',
      subtitle: '"${t.userText}"',
      onTap: t.feedback == null
          ? null
          : () => showFeedbackSheet(context, turn: t, targetVocab: vocab),
    );
  }
}

/// Máy chủ chờ AI chấm xong các câu cuối, có thể mất vài giây.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 16),
        Text('Đang chấm nốt các câu cuối…'),
      ],
    ),
  );
}
