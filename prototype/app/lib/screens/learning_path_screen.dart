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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'Lộ trình ôn tập',
                style: Theme.of(
                  context,
                ).textTheme.headlineMedium?.copyWith(fontSize: 24),
              ),
            ),
            const TabBar(
              tabs: [
                Tab(text: 'Từ vựng'),
                Tab(text: 'Ngữ pháp'),
                Tab(text: 'Phát âm IPA'),
              ],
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
    final levels = <String>{for (final deck in d.path.vocabDecks) deck.level};
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        for (final level in levels) ...[
          SectionTitle('$level · ${Labels.levels[level] ?? ''}'),
          for (final deck in d.path.vocabDecks.where((x) => x.level == level))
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
      ],
    );
  }

  Widget _grammarTab(_PathData d) {
    final errorCount = {
      for (final e in d.profile.errorProfile) e.type: e.count,
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        for (final level in d.path.grammarLevels) ...[
          SectionTitle('${level.level} · ${level.nameVi}'),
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
      ],
    );
  }

  Widget _ipaTab(List<IpaGroup> groups) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Text(
          'Bảng 44 âm tiếng Anh. Bấm vào một âm để xem từ ví dụ và nghe. '
          'Đây là bảng tham khảo, ứng dụng không chấm phát âm.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
        ),
        for (final g in groups) ...[
          SectionTitle('${g.nameVi} (${g.sounds.length})'),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              for (final s in g.sounds)
                Material(
                  color: AppColors.lightMint,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => showIpaSheet(context, s),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '/${s.symbol}/',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        Text(
                          s.word,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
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
    final finished = done != null && done! >= total;
    final status = done == null
        ? null
        : finished
        ? 'Đã học'
        : 'Đang học';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: highlight ? AppColors.primaryGreen : AppColors.border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (status != null) TagChip(status, filled: finished),
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 13,
                      color: highlight
                          ? AppColors.primaryGreen
                          : AppColors.textMuted,
                    ),
                  ),
                ],
                if (total > 1) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (done ?? 0) / total,
                            minHeight: 6,
                            backgroundColor: AppColors.lightMint,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${done ?? 0}/$total bài',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
