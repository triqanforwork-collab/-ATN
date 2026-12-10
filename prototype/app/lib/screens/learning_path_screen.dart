import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/learning.dart';
import '../models/user_profile.dart';
import 'common_widgets.dart';
import 'lesson_screens.dart';

/// Lộ trình ôn tập (LEARN-01): 3 tab Từ vựng (A1–B2), Ngữ pháp (A1–C2),
/// Phát âm IPA. Nội dung đọc từ assets/mock/learning_path.json.
class LearningPathScreen extends StatefulWidget {
  final MockRepository repository;

  const LearningPathScreen({super.key, required this.repository});

  @override
  State<LearningPathScreen> createState() => _LearningPathScreenState();
}

class _PathData {
  final LearningPath path;
  final Map<String, int> progress;
  final UserProfile profile;
  const _PathData(this.path, this.progress, this.profile);
}

class _LearningPathScreenState extends State<LearningPathScreen> {
  late Future<_PathData> _future = _load();

  MockRepository get _repo => widget.repository;

  Future<_PathData> _load() async => _PathData(
    await _repo.getLearningPath(),
    await _repo.getLearningProgress(),
    await _repo.getUserProfile(),
  );

  /// Mở màn con rồi tải lại tiến độ khi quay về.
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
    return SafeArea(
      child: DefaultTabController(
        length: 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: ScreenHeader('Lộ trình ôn tập'),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: PillTabs(['Từ vựng', 'Ngữ pháp', 'Phát âm IPA']),
            ),
            Expanded(
              child: FutureBuilder<_PathData>(
                future: _future,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final d = snapshot.data!;
                  return TabBarView(
                    children: [
                      _vocabTab(d),
                      _grammarTab(d),
                      _ipaTab(d.path.ipaGroups),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _vocabTab(_PathData d) {
    final decks = d.path.vocabDecks;
    final levels = <String>{for (final deck in decks) deck.level};
    int words(VocabDeck deck) =>
        deck.lessons.fold(0, (n, l) => n + l.words.length);
    final started = decks.where((x) => d.progress[x.id] != null).length;

    // Mỗi trình độ là một viên thuốc; danh sách chủ đề nằm ở màn con, nên thêm
    // dữ liệu sau này tab không dài ra.
    List<Widget> deckRows(
      Map<String, int> progress,
      String level,
      Future<void> Function(Widget) open,
    ) => [
      for (final deck in decks.where((x) => x.level == level))
        ProgressCard(
          title: deck.titleVi,
          subtitle: '${deck.lessons.length} bài · ${words(deck)} từ',
          done: progress[deck.id],
          total: deck.lessons.length,
          onTap: () => open(DeckScreen(repository: _repo, deck: deck)),
        ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        HeroCard(
          eyebrow: 'Từ vựng theo chủ đề',
          title: 'A1 – B2',
          body:
              '${decks.length} chủ đề · ${decks.fold(0, (n, x) => n + words(x))} '
              'từ · đã mở $started chủ đề',
        ),
        for (final level in levels)
          Builder(
            builder: (context) {
              final inLevel = decks.where((x) => x.level == level).toList();
              final done = inLevel
                  .where((x) => (d.progress[x.id] ?? 0) >= x.lessons.length)
                  .length;
              return LevelPill(
                level: level,
                title: 'Trình độ ${Labels.levels[level]?.toLowerCase() ?? ''}',
                subtitle:
                    '$level · ${inLevel.length} chủ đề · '
                    '${inLevel.fold(0, (n, x) => n + words(x))} từ',
                done: done,
                total: inLevel.length,
                onTap: () => _open(
                  _LevelScreen(
                    repository: _repo,
                    eyebrow: 'Từ vựng · $level',
                    title:
                        'Trình độ ${Labels.levels[level]?.toLowerCase() ?? ''}',
                    body: '${inLevel.length} chủ đề',
                    rows: (progress, open) => deckRows(progress, level, open),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _grammarTab(_PathData d) {
    final errorCount = {
      for (final e in d.profile.errorProfile) e.type: e.count,
    };
    final topics = d.path.grammarLevels.fold(0, (n, l) => n + l.topics.length);

    List<Widget> topicRows(
      Map<String, int> progress,
      GrammarLevel level,
      Future<void> Function(Widget) open,
    ) => [
      for (final topic in level.topics)
        ProgressCard(
          title: topic.titleVi,
          // Nối với hồ sơ lỗi: chủ điểm ứng với lỗi hay sai được đánh dấu.
          subtitle: errorCount[topic.errorType] != null
              ? 'Bạn hay sai · ${errorCount[topic.errorType]} lỗi gần đây'
              : null,
          highlight: errorCount[topic.errorType] != null,
          done: progress[topic.id],
          total: 1,
          onTap: () => open(
            GrammarTopicScreen(repository: _repo, topic: topic, level: level),
          ),
        ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        HeroCard(
          eyebrow: 'Ngữ pháp',
          title: 'A1 – C2',
          body:
              '${d.path.grammarLevels.length} trình độ · $topics chủ điểm. '
              'Chủ điểm bạn hay sai được đánh dấu.',
        ),
        for (final level in d.path.grammarLevels)
          Builder(
            builder: (context) {
              final weak = level.topics
                  .where((t) => errorCount[t.errorType] != null)
                  .length;
              final done = level.topics
                  .where((t) => (d.progress[t.id] ?? 0) >= 1)
                  .length;
              return LevelPill(
                level: level.level,
                title: 'Trình độ ${level.nameVi.toLowerCase()}',
                subtitle: weak > 0
                    ? '${level.level} · $weak chủ điểm bạn hay sai'
                    : '${level.level} · ${level.topics.length} chủ điểm',
                highlight: weak > 0,
                done: done,
                total: level.topics.length,
                onTap: () => _open(
                  _LevelScreen(
                    repository: _repo,
                    eyebrow: 'Ngữ pháp · ${level.level}',
                    title: 'Trình độ ${level.nameVi.toLowerCase()}',
                    body: '${level.topics.length} chủ điểm',
                    rows: (progress, open) => topicRows(progress, level, open),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _ipaTab(List<IpaGroup> groups) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        const HeroCard(
          eyebrow: 'Bảng tham khảo',
          title: '44 âm tiếng Anh',
          body:
              'Bấm vào một âm để xem từ ví dụ và nghe. Ứng dụng không chấm '
              'phát âm.',
        ),
        for (final (i, g) in groups.indexed)
          LevelPill(
            // Dùng lại bảng màu theo vị trí nhóm cho ô biểu tượng.
            level: LevelPill.order[i % LevelPill.order.length],
            icon: Icons.graphic_eq,
            title: g.nameVi,
            subtitle:
                '${g.sounds.length} âm · ${g.sounds.take(4).map((s) => '/${s.symbol}/').join(' ')}',
            onTap: () => _open(
              _LevelScreen(
                repository: _repo,
                eyebrow: 'Phát âm IPA',
                title: g.nameVi,
                body: '${g.sounds.length} âm',
                rows: (_, _) => [_IpaGrid(g)],
              ),
            ),
          ),
      ],
    );
  }
}

/// Viên thuốc một trình độ / nhóm: ô minh họa màu pastel, tiêu đề, phụ đề,
/// thanh tiến độ mảnh, mũi tên. Bấm để mở danh sách bên trong.
class LevelPill extends StatelessWidget {
  final String level;
  final IconData? icon;
  final String title;
  final String subtitle;
  final bool highlight;
  final int? done;
  final int? total;
  final VoidCallback onTap;

  const LevelPill({
    super.key,
    required this.level,
    this.icon,
    required this.title,
    required this.subtitle,
    this.highlight = false,
    this.done,
    this.total,
    required this.onTap,
  });

  static const order = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

  // Nền pastel nhạt + biểu tượng đậm cùng tông (tương phản biểu tượng ≥ 3:1).
  static const _style = {
    'A1': (Color(0xFFE3F6E8), Color(0xFF1E7E47), Icons.abc),
    'A2': (Color(0xFFEDE7FB), Color(0xFF5B3FA8), Icons.chat_bubble_outline),
    'B1': (Color(0xFFFFF3D6), Color(0xFF8A5A00), Icons.work_outline),
    'B2': (Color(0xFFFFE6DA), Color(0xFFA6431A), Icons.public),
    'C1': (Color(0xFFDDEFFC), Color(0xFF1D5F99), Icons.school_outlined),
    'C2': (Color(0xFFFCE4EC), Color(0xFF9C2A55), Icons.workspace_premium),
  };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (bg, fg, defaultIcon) = _style[level] ?? _style['A1']!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.lightMint,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.white, width: 2),
                  ),
                  child: Icon(icon ?? defaultIcon, color: fg, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: t.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(
                          color: highlight ? AppColors.primaryGreen : null,
                          fontWeight: highlight ? FontWeight.w700 : null,
                        ),
                      ),
                      if (total != null && total! > 0) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: (done ?? 0) / total!,
                                  minHeight: 5,
                                  backgroundColor: AppColors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('${done ?? 0}/$total', style: t.labelMedium),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Màn con của một viên thuốc: thẻ chính + danh sách chủ đề trong một khối.
/// Tự tải lại tiến độ khi quay về từ bài học.
class _LevelScreen extends StatefulWidget {
  final MockRepository repository;
  final String eyebrow;
  final String title;
  final String body;
  final List<Widget> Function(
    Map<String, int> progress,
    Future<void> Function(Widget screen) open,
  )
  rows;

  const _LevelScreen({
    required this.repository,
    required this.eyebrow,
    required this.title,
    required this.body,
    required this.rows,
  });

  @override
  State<_LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<_LevelScreen> {
  late Future<Map<String, int>> _future = widget.repository
      .getLearningProgress();

  /// Mở bài học rồi tải lại tiến độ khi quay về.
  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) {
      setState(() {
        _future = widget.repository.getLearningProgress();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: FutureBuilder<Map<String, int>>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              HeroCard(
                eyebrow: widget.eyebrow,
                title: widget.title,
                body: widget.body,
              ),
              SectionGroup(children: widget.rows(snapshot.data!, _open)),
            ],
          );
        },
      ),
    );
  }
}

/// Lưới âm IPA của một nhóm.
class _IpaGrid extends StatelessWidget {
  final IpaGroup group;
  const _IpaGrid(this.group);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(4),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (final s in group.sounds)
          Material(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => showIpaSheet(context, s),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('/${s.symbol}/', style: t.titleLarge),
                  Text(s.word, style: t.bodySmall),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Thẻ có thanh tiến độ: dùng cho thẻ từ vựng, chủ điểm ngữ pháp và lịch sử.
///
/// [done] null = chưa mở học; nhỏ hơn [total] = đang học dở; bằng = đã học.
class ProgressCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int? done;
  final int total;
  final bool highlight;
  final VoidCallback onTap;

  const ProgressCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.done,
    required this.total,
    this.highlight = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final finished = done != null && done! >= total;
    // Trạng thái hiện bằng ô biểu tượng + chữ nhỏ, không dùng viên nền đậm
    // (rà soát 10/12: viên "Đã học" trông giống nút bấm).
    final (IconData icon, Color fg, Color bg) = finished
        ? (Icons.check, AppColors.white, AppColors.primaryGreen)
        : done != null
        ? (Icons.play_arrow_rounded, AppColors.primaryGreen, AppColors.white)
        : (Icons.circle_outlined, AppColors.textMuted, AppColors.white);
    final status = done == null ? null : (finished ? 'Đã học' : 'Đang học');

    return GroupTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: fg, size: 22),
      ),
      title: title,
      subtitle: [?status, ?subtitle].join(' · ').ifEmptyNull,
      subtitleColor: highlight ? AppColors.primaryGreen : null,
      trailing: total > 1
          ? SizedBox(
              width: 56,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${done ?? 0}/$total', style: t.labelMedium),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (done ?? 0) / total,
                      minHeight: 6,
                      backgroundColor: AppColors.white,
                    ),
                  ),
                ],
              ),
            )
          : const Icon(Icons.chevron_right, color: AppColors.textMuted),
      onTap: onTap,
    );
  }
}

extension on String {
  String? get ifEmptyNull => isEmpty ? null : this;
}
