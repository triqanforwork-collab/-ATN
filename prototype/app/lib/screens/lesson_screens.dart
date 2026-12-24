import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/learning.dart';
import 'common_widgets.dart';

/// Nút nghe. Prototype chưa có thư viện TTS nên chỉ báo; bản thật dùng
/// `flutter_tts` (giọng đọc của máy, không gửi đi đâu).
void _speak(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text('Đọc "$text" (bản thật dùng giọng đọc của máy)')),
    );
}

/// Danh sách bài trong một thẻ từ vựng (LEARN-03).
class DeckScreen extends StatefulWidget {
  final MockRepository repository;
  final VocabDeck deck;

  const DeckScreen({super.key, required this.repository, required this.deck});

  @override
  State<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends State<DeckScreen> {
  int _done = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final p = await widget.repository.getLearningProgress();
    if (mounted) setState(() => _done = p[widget.deck.id] ?? 0);
  }

  Future<void> _openLesson(int index) async {
    await widget.repository.startLearning(widget.deck.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VocabLessonScreen(
          repository: widget.repository,
          deck: widget.deck,
          index: index,
        ),
      ),
    );
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final deck = widget.deck;
    final total = deck.lessons.length;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          HeroCard(
            eyebrow:
                'Từ vựng · ${deck.level} · ${Labels.levels[deck.level] ?? ''}',
            title: deck.titleVi,
            body: 'Đã học $_done/$total bài',
            extra: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : _done / total,
                  minHeight: 6,
                  backgroundColor: AppColors.white,
                ),
              ),
            ),
          ),
          SectionGroup(
            title: 'Các bài',
            children: [
              for (final (i, lesson) in deck.lessons.indexed)
                GroupTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i < _done
                          ? AppColors.primaryGreen
                          : AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: i < _done
                        ? const Icon(Icons.check, color: AppColors.white)
                        : Text(
                            '${i + 1}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                  ),
                  title: 'Bài ${i + 1}: ${lesson.titleVi}',
                  subtitle: lesson.words.map((w) => w.word).join(', '),
                  onTap: () => _openLesson(i),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Học một bài từ vựng bằng thẻ lật (LEARN-04, mặt sau LEARN-04a).
class VocabLessonScreen extends StatefulWidget {
  final MockRepository repository;
  final VocabDeck deck;
  final int index;

  const VocabLessonScreen({
    super.key,
    required this.repository,
    required this.deck,
    required this.index,
  });

  @override
  State<VocabLessonScreen> createState() => _VocabLessonScreenState();
}

class _VocabLessonScreenState extends State<VocabLessonScreen> {
  int _card = 0;
  bool _flipped = false;

  VocabLesson get _lesson => widget.deck.lessons[widget.index];

  Future<void> _finish() async {
    await widget.repository.completeLesson(widget.deck.id, widget.index);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Đã xong bài "${_lesson.titleVi}"')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final words = _lesson.words;
    final w = words[_card];
    final last = _card == words.length - 1;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(_lesson.titleVi)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Thẻ ${_card + 1}/${words.length}',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (_card + 1) / words.length,
                  minHeight: 6,
                  backgroundColor: AppColors.lightMint,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _flipped = !_flipped),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      key: ValueKey('$_card-$_flipped'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: _flipped
                            ? AppColors.heroMint
                            : AppColors.lightMint,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            w.word,
                            textAlign: TextAlign.center,
                            style: textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(w.ipa, style: textTheme.bodyMedium),
                          IconButton(
                            tooltip: 'Nghe',
                            icon: const Icon(
                              Icons.volume_up,
                              color: AppColors.primaryGreen,
                            ),
                            onPressed: () => _speak(context, w.word),
                          ),
                          if (_flipped) ...[
                            const SizedBox(height: 12),
                            Text(
                              w.meaningVi,
                              style: textTheme.titleMedium?.copyWith(
                                fontSize: 20,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              w.example,
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium?.copyWith(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ] else
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: Text(
                                'Bấm vào thẻ để xem nghĩa',
                                style: textTheme.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _card == 0
                          ? null
                          : () => setState(() {
                              _card--;
                              _flipped = false;
                            }),
                      child: const Text('Thẻ trước'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: last
                          ? _finish
                          : () => setState(() {
                              _card++;
                              _flipped = false;
                            }),
                      child: Text(last ? 'Hoàn thành bài' : 'Thẻ tiếp'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
                  await widget.repository.completeLesson(t.id, 0);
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
                    onPressed: () => _speak(context, en),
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
Future<void> showIpaSheet(BuildContext context, IpaSound s) {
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
            onPressed: () => _speak(context, s.word),
            icon: const Icon(Icons.volume_up),
            label: const Text('Nghe từ ví dụ'),
          ),
        ],
      ),
    ),
  );
}
