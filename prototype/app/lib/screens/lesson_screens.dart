import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../data/tts.dart';
import '../models/labels.dart';
import '../models/learning.dart';
import 'common_widgets.dart';

/// Một chủ điểm ngữ pháp (chưa có khung Figma).
class GrammarTopicScreen extends StatefulWidget {
  final MockRepository repository;
  final GrammarTopic topic;
  final GrammarLevel level;

  const GrammarTopicScreen({
    super.key,
    required this.repository,
    required this.topic,
    required this.level,
  });

  @override
  State<GrammarTopicScreen> createState() => _GrammarTopicScreenState();
}

class _GrammarTopicScreenState extends State<GrammarTopicScreen> {
  bool _done = false;

  @override
  void initState() {
    super.initState();
    final repo = widget.repository;
    repo.startLearning(widget.topic.id).then((_) async {
      final p = await repo.getLearningProgress();
      if (mounted) setState(() => _done = (p[widget.topic.id] ?? 0) >= 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.topic;
    return Scaffold(
      appBar: AppBar(),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton(
          onPressed: _done
              ? null
              : () async {
                  await widget.repository.completeTopic(t.id);
                  setState(() => _done = true);
                },
          child: Text(_done ? 'Đã học chủ điểm này' : 'Đánh dấu đã học'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          HeroCard(
            eyebrow:
                'Ngữ pháp · ${widget.level.level} · ${widget.level.nameVi}',
            title: t.titleVi,
            body: t.summaryVi,
            extra: t.errorType == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: StatPill(
                        'Lỗi: ${Labels.errorType(t.errorType!)}',
                        icon: Icons.priority_high,
                        iconColor: AppColors.feedbackAmber,
                        color: AppColors.white,
                      ),
                    ),
                  ),
          ),
          SectionGroup(
            title: 'Ví dụ',
            children: [
              for (final (en, vi) in t.examples)
                GroupTile(
                  icon: Icons.format_quote,
                  title: en,
                  subtitle: vi,
                  trailing: IconButton(
                    tooltip: 'Nghe',
                    icon: const Icon(
                      Icons.volume_up,
                      color: AppColors.primaryGreen,
                    ),
                    onPressed: () =>
                        speak(context, en, widget.repository.ttsSpeed),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Chi tiết một âm IPA (bottom sheet ở tab Phát âm).
Future<void> showIpaSheet(BuildContext context, IpaSound s, double speed) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '/${s.symbol}/',
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w800,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 8),
          Text(s.word, style: Theme.of(context).textTheme.titleMedium),
          Text(s.wordIpa, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => speak(context, s.word, speed),
            icon: const Icon(Icons.volume_up),
            label: const Text('Nghe từ ví dụ'),
          ),
        ],
      ),
    ),
  );
}
