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
    final textTheme = Theme.of(context).textTheme;
    final errors = a.grammar.errors;
    final small = textTheme.bodyMedium?.copyWith(fontSize: 13);

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(
          'Góp ý câu của bạn',
          style: textTheme.titleMedium?.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 6),
        Text(
          '"${turn.userText}"',
          style: textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
        ),
        const SizedBox(height: 14),
        CardBox(
          color: AppColors.lightMint,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Điểm làm tốt',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryGreen,
                ),
              ),
              const SizedBox(height: 4),
              Text(a.positiveNoteVi, style: small),
            ],
          ),
        ),
        SectionTitle(
          errors.isEmpty ? 'Ngữ pháp' : 'Ngữ pháp (${errors.length} lỗi)',
        ),
        if (errors.isEmpty)
          Text('Không có lỗi ngữ pháp.', style: small)
        else
          // Luật góp ý: tối đa 3 lỗi mỗi lượt.
          for (final e in errors.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CardBox(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(
                          e.span,
                          style: const TextStyle(
                            color: AppColors.errorRed,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        const Text('→'),
                        Text(
                          e.correction,
                          style: const TextStyle(
                            color: AppColors.primaryGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${Labels.errorType(e.type)} · ${e.explanationVi}',
                      style: small,
                    ),
                  ],
                ),
              ),
            ),
        const SectionTitle('Mức độ phù hợp'),
        Row(
          children: [
            TagChip(
              Labels.relevance[a.relevance.label] ?? a.relevance.label,
              filled: a.relevance.label == 'relevant',
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(a.relevance.explanationVi, style: small)),
          ],
        ),
        const SectionTitle('Từ vựng mục tiêu'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in scenario.targetVocab)
              TagChip(v, filled: a.vocab.used.contains(v)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Nền đậm = đã dùng · viền = chưa dùng',
          style: small?.copyWith(fontSize: 12),
        ),
        const SectionTitle('Độ trôi chảy'),
        Text(
          '${a.fluency.wordsPerMinute} từ/phút · '
          '${a.fluency.longPauses == 0 ? 'không ngừng dài' : '${a.fluency.longPauses} lần ngừng dài'}',
          style: small,
        ),
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}
