import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/labels.dart';
import '../models/scenario.dart';
import '../models/session.dart';
import 'common_widgets.dart';

/// Góp ý chi tiết một lượt nói (PRAC-04, UR-15), mở dạng bottom sheet.
Future<void> showFeedbackSheet(
  BuildContext context, {
  required Turn turn,
  required Scenario scenario,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.white,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, controller) =>
          _FeedbackBody(turn: turn, scenario: scenario, controller: controller),
    ),
  );
}

class _FeedbackBody extends StatelessWidget {
  final Turn turn;
  final Scenario scenario;
  final ScrollController controller;

  const _FeedbackBody({
    required this.turn,
    required this.scenario,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final a = turn.analysis;
    final t = Theme.of(context).textTheme;
    final errors = a.grammar.errors;
    final relevant = a.relevance.label == 'relevant';

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text('Góp ý câu của bạn', style: t.titleLarge),
        const SizedBox(height: 6),
        Text(
          '"${turn.userText}"',
          style: t.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
        ),
        const SizedBox(height: 14),
        // Luật góp ý: luôn nêu một điểm làm tốt trước.
        Container(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.heroMint,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.thumb_up_alt_outlined,
                color: AppColors.darkGreen,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Điểm làm tốt', style: t.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      a.positiveNoteVi,
                      style: t.bodySmall?.copyWith(color: AppColors.darkGreen),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SectionGroup(
          title: errors.isEmpty
              ? 'Ngữ pháp'
              : 'Ngữ pháp · ${errors.length} lỗi',
          children: [
            if (errors.isEmpty)
              const GroupTile(
                icon: Icons.check_circle_outline,
                title: 'Không có lỗi ngữ pháp',
              )
            else
              // Luật góp ý: tối đa 3 lỗi mỗi lượt.
              for (final e in errors.take(3)) _ErrorTile(e),
          ],
        ),
        SectionGroup(
          title: 'Mức độ phù hợp',
          children: [
            GroupTile(
              icon: relevant ? Icons.check_circle_outline : Icons.help_outline,
              iconColor: relevant
                  ? AppColors.primaryGreen
                  : AppColors.feedbackAmber,
              title: Labels.relevance[a.relevance.label] ?? a.relevance.label,
              subtitle: a.relevance.explanationVi,
            ),
          ],
        ),
        SectionGroup(
          title: 'Từ vựng mục tiêu',
          titleTrailing: Text('Nền đậm = đã dùng', style: t.bodySmall),
          padding: const EdgeInsets.all(12),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in scenario.targetVocab)
                  TagChip(v, filled: a.vocab.used.contains(v)),
              ],
            ),
          ],
        ),
        SectionGroup(
          title: 'Độ trôi chảy',
          children: [
            GroupTile(
              icon: Icons.speed,
              title: '${a.fluency.wordsPerMinute} từ/phút',
              subtitle: a.fluency.longPauses == 0
                  ? 'Không ngừng dài'
                  : '${a.fluency.longPauses} lần ngừng dài',
            ),
          ],
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}

/// Một lỗi ngữ pháp: đoạn sai gạch đỏ → sửa xanh, lời giải thích đầy đủ
/// (không cắt dòng như GroupTile, vì đây là nội dung chính của góp ý).
class _ErrorTile extends StatelessWidget {
  final GrammarError e;
  const _ErrorTile(this.e);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.priority_high,
              color: AppColors.feedbackAmber,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(
                      e.span,
                      style: t.titleMedium?.copyWith(
                        color: AppColors.errorRed,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                    Text('→', style: t.titleMedium),
                    Text(
                      e.correction,
                      style: t.titleMedium?.copyWith(
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${Labels.errorType(e.type)} · ${e.explanationVi}',
                  style: t.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
