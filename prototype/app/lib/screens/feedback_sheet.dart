import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/labels.dart';
import '../models/session.dart';
import 'common_widgets.dart';

/// Góp ý chi tiết một lượt nói (PRAC-04, UR-15), mở dạng bottom sheet.
/// Chỉ gọi khi lượt đã chấm xong.
Future<void> showFeedbackSheet(
  BuildContext context, {
  required Turn turn,
  required List<String> targetVocab,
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
      builder: (context, controller) => _FeedbackBody(
        turn: turn,
        targetVocab: targetVocab,
        controller: controller,
      ),
    ),
  );
}

class _FeedbackBody extends StatelessWidget {
  final Turn turn;
  final List<String> targetVocab;
  final ScrollController controller;

  const _FeedbackBody({
    required this.turn,
    required this.targetVocab,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final f = turn.feedback!;
    final t = Theme.of(context).textTheme;
    final errors = f.errors;
    final relevant = f.relevance == 'relevant';
    final fluency = f.fluency;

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
                      f.praiseVi,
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
              for (final e in errors) _ErrorTile(e),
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
              title: Labels.relevance[f.relevance] ?? f.relevance,
              subtitle: f.relevanceReasonVi,
            ),
          ],
        ),
        SectionGroup(
          title: 'Từ vựng mục tiêu',
          titleTrailing: Text('Nền đậm = đã dùng', style: t.bodySmall),
          padding: const EdgeInsets.all(12),
          children: [
            Text(
              f.usedVocab.isEmpty
                  ? 'Câu này chưa dùng từ nào.'
                  : 'Câu này dùng: ${f.usedVocab.join(', ')}.',
              style: t.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // Từ đã dùng ở câu trước cũng tính là đã dùng.
                for (final v in targetVocab)
                  TagChip(v, filled: !f.unusedVocab.contains(v)),
              ],
            ),
          ],
        ),
        SectionGroup(
          title: 'Độ trôi chảy',
          children: [
            GroupTile(
              icon: Icons.speed,
              title: fluency == null
                  ? 'Câu ngắn nên chưa đo được'
                  : '${fluency.wordsPerMinute} từ/phút',
              subtitle: switch (fluency?.longPauses) {
                null => 'Nói từ 5 từ trở lên để xem tốc độ',
                0 => 'Không ngừng dài',
                final n => '$n lần ngừng dài',
              },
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
