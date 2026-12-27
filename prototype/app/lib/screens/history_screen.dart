import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/api.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/learning.dart';
import '../models/session.dart';
import 'common_widgets.dart';
import 'learning_path_screen.dart';
import 'lesson_screens.dart';
import 'summary_screen.dart';
import 'vocab_path_screen.dart';

/// Lịch sử (ACC-01): tab Phiên hội thoại (UR-19, trống = ACC-01a) và tab
/// Bài ôn tập (ACC-01b: bài đang học dở, đã học). Bấm một phiên để mở lại
/// tổng kết của phiên đó (FR-SUM-05).
class HistoryScreen extends StatelessWidget {
  final MockRepository repository;
  final VoidCallback onStartPractice;

  const HistoryScreen({
    super.key,
    required this.repository,
    required this.onStartPractice,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DefaultTabController(
        length: 2,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: ScreenHeader('Lịch sử'),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: PillTabs(['Phiên hội thoại', 'Bài ôn tập']),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _SessionHistory(
                    repository: repository,
                    onStartPractice: onStartPractice,
                  ),
                  _ReviewHistory(repository: repository),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tab "Phiên hội thoại": các phiên đã kết thúc, lấy từ máy chủ. Xu hướng lỗi
/// (FR-SUM-06) thêm vào đây khi có hồ sơ lỗi (PB-39).
class _SessionHistory extends StatefulWidget {
  final MockRepository repository;
  final VoidCallback onStartPractice;
  const _SessionHistory({
    required this.repository,
    required this.onStartPractice,
  });

  @override
  State<_SessionHistory> createState() => _SessionHistoryState();
}

class _SessionHistoryState extends State<_SessionHistory> {
  late Future<List<SessionItem>> _future = widget.repository.getSessions();

  void _open(SessionItem s) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SummaryScreen(
        repository: widget.repository,
        sessionId: s.id,
        past: true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SessionItem>>(
    future: _future,
    builder: (context, snapshot) => switch (snapshot) {
      AsyncSnapshot(connectionState: != ConnectionState.done) => const Center(
        child: CircularProgressIndicator(),
      ),
      AsyncSnapshot(:final error?) => _message(
        'Chưa tải được lịch sử',
        error is ApiException ? error.message : 'Bạn thử lại sau nhé.',
        'Thử lại',
        () => setState(() {
          _future = widget.repository.getSessions();
        }),
      ),
      AsyncSnapshot(data: final sessions?) when sessions.isNotEmpty => _list(
        sessions,
      ),
      _ => _message(
        'Bạn chưa luyện phiên nào',
        'Các phiên đã luyện sẽ hiện ở đây.',
        'Chọn tình huống',
        widget.onStartPractice,
      ),
    },
  );

  Widget _message(String title, String text, String action, VoidCallback go) =>
      ListView(
        padding: const EdgeInsets.fromLTRB(20, 60, 20, 20),
        children: [
          EmptyState(
            title: title,
            message: text,
            actionLabel: action,
            onAction: go,
          ),
        ],
      );

  Widget _list(List<SessionItem> sessions) {
    final textTheme = Theme.of(context).textTheme;
    final scores = sessions.map((s) => s.score).nonNulls;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        HeroCard(
          eyebrow: 'Tổng quan',
          title: '${sessions.length} phiên đã luyện',
          body: scores.isEmpty
              ? 'Chưa phiên nào có điểm'
              : 'Điểm trung bình '
                    '${(scores.reduce((a, b) => a + b) / scores.length).round()}'
                    '/100',
        ),
        SectionGroup(
          title: 'Các phiên đã luyện',
          children: [
            for (final s in sessions)
              GroupTile(
                icon: Icons.forum_outlined,
                title: s.titleVi,
                subtitle:
                    '${Labels.day(s.endedAt)} · ${Labels.mode(s.mode.name)}',
                onTap: () => _open(s),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.score == null ? '–' : '${s.score}',
                          style: textTheme.titleLarge?.copyWith(
                            color: AppColors.primaryGreen,
                          ),
                        ),
                        Text(
                          s.score == null ? 'chưa có điểm' : 'điểm',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.textMuted),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Tab "Bài ôn tập": thẻ từ vựng / chủ điểm ngữ pháp đã mở, chia đang học dở
/// và đã học. Bấm để học tiếp.
class _ReviewHistory extends StatefulWidget {
  final MockRepository repository;
  const _ReviewHistory({required this.repository});

  @override
  State<_ReviewHistory> createState() => _ReviewHistoryState();
}

class _ReviewItem {
  final String title;
  final String subtitle;
  final int done;
  final int total;
  final Widget screen;
  const _ReviewItem(
    this.title,
    this.subtitle,
    this.done,
    this.total,
    this.screen,
  );
}

class _ReviewHistoryState extends State<_ReviewHistory> {
  late Future<List<_ReviewItem>> _future = _load();

  Future<List<_ReviewItem>> _load() async {
    final repo = widget.repository;
    final path = await repo.getLearningPath();
    final progress = await repo.getLearningProgress();
    return [
      for (final l in path.vocabLessons)
        if (VocabProgress.of(progress, l) case final p when p.started)
          _ReviewItem(
            l.titleVi,
            'Từ vựng · ${l.level}',
            // Hai bước cần cho một bài: học thẻ và luyện tập.
            p.quizPassed
                ? 2
                : p.cardsDone
                ? 1
                : 0,
            2,
            VocabPathScreen(
              repository: repo,
              level: l.level,
              openLessonId: l.id,
            ),
          ),
      for (final l in path.grammarLevels)
        for (final t in l.topics)
          if (progress[t.id] != null)
            _ReviewItem(
              t.titleVi,
              'Ngữ pháp · ${l.level}',
              progress[t.id]!,
              1,
              GrammarTopicScreen(repository: repo, topic: t, level: l),
            ),
    ];
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<_ReviewItem>>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(top: 40),
            child: EmptyState(
              title: 'Chưa có bài ôn tập',
              message: 'Mở tab Củng cố để bắt đầu học từ vựng, ngữ pháp.',
            ),
          );
        }
        final learning = items.where((i) => i.done < i.total).toList();
        final finished = items.where((i) => i.done >= i.total).toList();
        Widget card(_ReviewItem i) => ProgressCard(
          title: i.title,
          subtitle: i.subtitle,
          done: i.done,
          total: i.total,
          onTap: () => _open(i.screen),
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            if (learning.isNotEmpty)
              SectionGroup(
                title: 'Đang học dở (${learning.length})',
                children: learning.map(card).toList(),
              ),
            if (finished.isNotEmpty)
              SectionGroup(
                title: 'Đã học (${finished.length})',
                children: finished.map(card).toList(),
              ),
          ],
        );
      },
    );
  }
}
