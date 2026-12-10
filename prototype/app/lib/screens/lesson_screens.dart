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

/// Danh sách bài trong một thẻ từ vựng (LEARN-02).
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
    return Scaffold(
      appBar: AppBar(title: Text(deck.titleVi)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${deck.level} · ${Labels.levels[deck.level] ?? ''} · '
            'Đã học $_done/${deck.lessons.length} bài',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          for (final (i, lesson) in deck.lessons.indexed)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.border),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: i < _done
                      ? AppColors.primaryGreen
                      : AppColors.lightMint,
                  child: i < _done
                      ? const Icon(Icons.check, color: AppColors.white)
                      : Text('${i + 1}'),
                ),
                title: Text('Bài ${i + 1}: ${lesson.titleVi}'),
                subtitle: Text(lesson.words.map((w) => w.word).join(', ')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openLesson(i),
              ),
            ),
        ],
      ),
    );
  }
}

/// Học một bài từ vựng bằng thẻ lật (LEARN-03).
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
              const SizedBox(height: 20),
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
                        color: _flipped ? AppColors.lightMint : AppColors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border, width: 1.5),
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
                                style: textTheme.bodyMedium?.copyWith(
                                  fontSize: 13,
                                ),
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

/// Một chủ điểm ngữ pháp (LEARN-04).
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
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Ngữ pháp')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            t.titleVi,
            style: textTheme.headlineMedium?.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              TagChip('${widget.level.level} · ${widget.level.nameVi}'),
              if (t.errorType != null)
                TagChip('Lỗi: ${Labels.errorType(t.errorType!)}'),
            ],
          ),
          const SectionTitle('Cách dùng'),
          CardBox(
            color: AppColors.lightMint,
            child: Text(
              t.summaryVi,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.darkGreen),
            ),
          ),
          const SectionTitle('Ví dụ'),
          for (final (en, vi) in t.examples)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(en),
              subtitle: Text(vi),
              trailing: IconButton(
                tooltip: 'Nghe',
                icon: const Icon(
                  Icons.volume_up,
                  color: AppColors.primaryGreen,
                ),
                onPressed: () => _speak(context, en),
              ),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _done
                ? null
                : () async {
                    await widget.repository.completeLesson(t.id, 0);
                    setState(() => _done = true);
                  },
            child: Text(_done ? 'Đã học chủ điểm này' : 'Đánh dấu đã học'),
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
