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
    final words = decks.fold(
      0,
      (n, deck) => n + deck.lessons.fold(0, (m, l) => m + l.words.length),
    );
    final started = decks.where((x) => d.progress[x.id] != null).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        HeroCard(
          eyebrow: 'Từ vựng theo chủ đề',
          title: 'A1 – B2',
          body:
              '${decks.length} chủ đề · $words từ · '
              'đã mở $started chủ đề',
        ),
        for (final level in levels)
          SectionGroup(
            title: '$level · ${Labels.levels[level] ?? ''}',
            children: [
              for (final deck in decks.where((x) => x.level == level))
                ProgressCard(
                  title: deck.titleVi,
                  subtitle:
                      '${deck.lessons.length} bài · '
                      '${deck.lessons.fold(0, (n, l) => n + l.words.length)} từ',
                  done: d.progress[deck.id],
                  total: deck.lessons.length,
                  onTap: () => _open(DeckScreen(repository: _repo, deck: deck)),
                ),
            ],
          ),
      ],
    );
  }

  Widget _grammarTab(_PathData d) {
    final errorCount = {
      for (final e in d.profile.errorProfile) e.type: e.count,
    };
    final topics = d.path.grammarLevels.fold(0, (n, l) => n + l.topics.length);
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
          SectionGroup(
            title: '${level.level} · ${level.nameVi}',
            children: [
              for (final topic in level.topics)
                ProgressCard(
                  title: topic.titleVi,
                  // Nối với hồ sơ lỗi: chủ điểm ứng với lỗi hay sai được đánh dấu.
                  subtitle: errorCount[topic.errorType] != null
                      ? 'Bạn hay sai · ${errorCount[topic.errorType]} lỗi gần đây'
                      : null,
                  highlight: errorCount[topic.errorType] != null,
                  done: d.progress[topic.id],
                  total: 1,
                  onTap: () => _open(
                    GrammarTopicScreen(
                      repository: _repo,
                      topic: topic,
                      level: level,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _ipaTab(List<IpaGroup> groups) {
    final t = Theme.of(context).textTheme;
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
        for (final g in groups)
          SectionGroup(
            title: '${g.nameVi} (${g.sounds.length})',
            padding: const EdgeInsets.all(10),
            children: [
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (final s in g.sounds)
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
              ),
            ],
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
