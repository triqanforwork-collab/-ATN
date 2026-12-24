import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/learning.dart';
import '../models/scenario.dart';
import '../models/user_profile.dart';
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

  Future<(UserProfile, List<Scenario>)> _load() async =>
      (await repository.getUserProfile(), await repository.getScenarios());

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
                  _sessionsTab(textTheme),
                  _ReviewHistory(repository: repository),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openSummary(BuildContext context, SessionHistoryItem h, Scenario s) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SummaryScreen(
          repository: repository,
          scenario: s,
          mode: PracticeMode.values.byName(h.mode),
          turns: h.turns,
          completedMilestones: h.summary.milestonesCompleted.toSet(),
          past: h,
        ),
      ),
    );
  }

  Widget _sessionsTab(TextTheme textTheme) {
    return FutureBuilder<(UserProfile, List<Scenario>)>(
      future: _load(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final (profile, scenarios) = snapshot.data!;
        final byId = {for (final s in scenarios) s.id: s};

        if (repository.isNewUser || profile.history.isEmpty) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 40),
              EmptyState(
                title: 'Bạn chưa luyện phiên nào',
                message: 'Các phiên đã luyện và xu hướng lỗi sẽ hiện ở đây.',
                actionLabel: 'Chọn tình huống',
                onAction: onStartPractice,
              ),
            ],
          );
        }

        final avg = profile.history.isEmpty
            ? 0
            : profile.history.fold(0, (n, h) => n + h.avgScore) ~/
                  profile.history.length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            HeroCard(
              eyebrow: 'Tổng quan',
              title: '${profile.history.length} phiên đã luyện',
              body: 'Điểm trung bình $avg/100',
            ),
            SectionGroup(
              title: 'Xu hướng lỗi · 4 tuần gần đây',
              children: [
                for (final t in profile.errorTrend)
                  GroupTile(
                    icon: t.to < t.from
                        ? Icons.trending_down
                        : t.to > t.from
                        ? Icons.trending_up
                        : Icons.trending_flat,
                    iconColor: t.to > t.from
                        ? AppColors.errorRed
                        : AppColors.primaryGreen,
                    title: Labels.errorType(t.type),
                    subtitle: '${t.from} → ${t.to} lỗi',
                    trailing: Text(
                      t.to < t.from
                          ? 'giảm ${t.from - t.to}'
                          : t.to > t.from
                          ? 'tăng ${t.to - t.from}'
                          : 'giữ nguyên',
                      style: textTheme.labelMedium?.copyWith(
                        color: t.to < t.from
                            ? AppColors.primaryGreen
                            : t.to > t.from
                            ? AppColors.errorRed
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
            SectionGroup(
              title: 'Các phiên đã luyện',
              children: [
                for (final h in profile.history)
                  GroupTile(
                    icon: Icons.forum_outlined,
                    title: byId[h.scenarioId]?.titleVi ?? h.scenarioId,
                    subtitle: '${Labels.date(h.date)} · ${Labels.mode(h.mode)}',
                    onTap: byId[h.scenarioId] == null
                        ? null
                        : () => _openSummary(context, h, byId[h.scenarioId]!),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${h.avgScore}',
                              style: textTheme.titleLarge?.copyWith(
                                color: AppColors.primaryGreen,
                              ),
                            ),
                            Text('điểm', style: textTheme.bodySmall),
                          ],
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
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
