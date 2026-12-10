import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/learning.dart';
import '../models/scenario.dart';
import '../models/user_profile.dart';
import 'common_widgets.dart';
import 'scenario_detail_screen.dart';

/// Trang chủ (HOME-01), bản người mới (HOME-01a), đang tải (HOME-01b)
/// và hộp thoại gợi ý lên trình độ (HOME-02). UR-08 · UR-09 · UR-10 · UR-11.
class HomeScreen extends StatefulWidget {
  final MockRepository repository;

  /// Gọi khi người học từ màn tổng kết bấm "Về trang chủ".
  final VoidCallback? onSessionFinished;

  const HomeScreen({
    super.key,
    required this.repository,
    this.onSessionFinished,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeData {
  final List<Scenario> scenarios;
  final UserProfile profile;
  final SurveyResult survey;
  final int streak;
  const _HomeData(this.scenarios, this.profile, this.survey, this.streak);
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _future;

  MockRepository get _repo => widget.repository;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_HomeData> _load() async {
    final data = _HomeData(
      await _repo.getScenarios(),
      await _repo.getUserProfile(),
      await _repo.getSurvey(),
      currentStreak(await _repo.getPracticeDates(), DateTime.now()),
    );
    if (_repo.levelUpPending) {
      _repo.levelUpPending = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showLevelUp(data.survey.level);
      });
    }
    return data;
  }

  Future<void> _openScenario(Scenario scenario) async {
    final finished = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ScenarioDetailScreen(repository: _repo, scenario: scenario),
      ),
    );
    if (finished == true) widget.onSessionFinished?.call();
  }

  /// HOME-02: gợi ý lên trình độ khi điểm cao ổn định.
  Future<void> _showLevelUp(String level) async {
    const order = ['A2', 'B1', 'B2'];
    final i = order.indexOf(level);
    if (i < 0 || i == order.length - 1) return;
    final next = order[i + 1];
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const MascotImage(size: 72),
        title: const Text('Bạn tiến bộ rõ rệt!'),
        content: Text(
          '3 phiên gần nhất ở trình độ $level của bạn đều đạt điểm cao. '
          'Thử chuyển lên $next để luyện tình huống khó hơn?\n\n'
          'Có thể đổi lại trong Hồ sơ.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            style: dialogButtonStyle,
            onPressed: () => Navigator.pop(context, true),
            child: Text('Lên $next'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Giữ $level'),
          ),
        ],
      ),
    );
    if (accepted == true) {
      _repo.survey = (await _repo.getSurvey()).copyWith(level: next);
      setState(() {
        _future = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FutureBuilder<_HomeData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: EmptyState(
                title: 'Chưa tải được trang chủ',
                message: 'Kiểm tra kết nối mạng rồi thử lại.',
                actionLabel: 'Thử lại',
                onAction: () => setState(() {
                  _future = _load();
                }),
              ),
            );
          }
          if (!snapshot.hasData) return const _HomeSkeleton();
          return _buildContent(snapshot.data!);
        },
      ),
    );
  }

  Widget _buildContent(_HomeData data) {
    final textTheme = Theme.of(context).textTheme;
    final name = (_repo.savedSession?.displayName ?? 'bạn').split(' ').last;
    final survey = data.survey;
    final byId = {for (final s in data.scenarios) s.id: s};

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chào $name!',
                    style: textTheme.headlineMedium?.copyWith(fontSize: 24),
                  ),
                  Text(
                    'Mục tiêu: ${Labels.goal(survey.goal).toLowerCase()} · '
                    '${survey.minutesPerDay} phút/ngày',
                    style: textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            // Bộ đếm chuỗi ngày học; bấm để xem lịch 7 ngày.
            ActionChip(
              avatar: const Icon(
                Icons.local_fire_department,
                color: Colors.deepOrange,
              ),
              label: Text(
                '${data.streak}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              tooltip: 'Chuỗi ngày học',
              onPressed: () => showStreakSheet(context, _repo),
            ),
          ],
        ),
        if (_repo.isNewUser)
          ..._newUserSections(data)
        else ...[
          const SectionTitle('Gợi ý hôm nay'),
          for (final r in data.profile.recommendations)
            if (byId[r.scenarioId] != null)
              _RecommendationCard(
                scenario: byId[r.scenarioId]!,
                reason: r.reasonVi,
                onTap: () => _openScenario(byId[r.scenarioId]!),
              ),
          const SectionTitle('Lỗi bạn hay gặp'),
          for (final e in data.profile.errorProfile.take(3))
            ValueBar(
              label: Labels.errorType(e.type),
              value: e.count,
              max: data.profile.errorProfile.first.count,
            ),
        ],
        SectionTitle('Tất cả tình huống (${data.scenarios.length})'),
        for (final s in data.scenarios)
          _ScenarioRow(scenario: s, onTap: () => _openScenario(s)),
      ],
    );
  }

  /// HOME-01a: chưa có phiên nào nên gợi ý chỉ dựa trên khảo sát.
  List<Widget> _newUserSections(_HomeData data) {
    final survey = data.survey;
    final pick = data.scenarios.firstWhere(
      (s) => s.level == survey.level && s.goal == survey.goal,
      orElse: () => data.scenarios.firstWhere(
        (s) => s.goal == survey.goal,
        orElse: () => data.scenarios.first,
      ),
    );
    return [
      const SectionTitle('Gợi ý cho bạn'),
      _RecommendationCard(
        scenario: pick,
        reason:
            'Hợp mục tiêu ${Labels.goal(survey.goal).toLowerCase()} và '
            'trình độ ${survey.level} bạn chọn trong khảo sát.',
        onTap: () => _openScenario(pick),
      ),
      const SectionTitle('Lỗi hay gặp'),
      const CardBox(
        child: EmptyState(
          title: 'Chưa có hồ sơ lỗi',
          message:
              'Sau phiên luyện đầu tiên, WeeSay sẽ ghi lại các lỗi bạn '
              'hay mắc để gợi ý bài phù hợp.',
        ),
      ),
    ];
  }
}

class _RecommendationCard extends StatelessWidget {
  final Scenario scenario;
  final String reason;
  final VoidCallback onTap;

  const _RecommendationCard({
    required this.scenario,
    required this.reason,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CardBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(scenario.titleVi, style: textTheme.titleMedium),
                ),
                TagChip(scenario.level),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.lightMint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Vì sao gợi ý',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    reason,
                    style: textTheme.bodyMedium?.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onTap,
                child: const Text('Luyện ngay →'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScenarioRow extends StatelessWidget {
  final Scenario scenario;
  final VoidCallback onTap;

  const _ScenarioRow({required this.scenario, required this.onTap});

  static const _icons = {
    'travel': Icons.flight_takeoff,
    'interview': Icons.badge_outlined,
    'work': Icons.business_center_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.lightMint,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          _icons[scenario.goal] ?? Icons.chat_bubble_outline,
          color: AppColors.primaryGreen,
        ),
      ),
      title: Text(scenario.titleVi),
      subtitle: Text(
        '${scenario.level} · ${scenario.targetVocab.length} từ mục tiêu',
      ),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}

/// HOME-01b: khối xám thay cho nội dung đang tải.
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget block(double h, [double? w]) => Container(
      height: h,
      width: w,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.lightMint,
        borderRadius: BorderRadius.circular(12),
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        block(28, 160),
        block(16, 220),
        const SizedBox(height: 12),
        block(130),
        block(130),
        block(18, 120),
        block(48),
        block(48),
      ],
    );
  }
}

/// Bottom sheet chuỗi ngày học: chuỗi hiện tại, dài nhất, lịch 7 ngày.
Future<void> showStreakSheet(BuildContext context, MockRepository repo) async {
  final days = await repo.getPracticeDates();
  if (!context.mounted) return;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  const weekday = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  final streak = currentStreak(days, today);

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department,
            size: 48,
            color: Colors.deepOrange,
          ),
          Text(
            '$streak ngày liên tiếp',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Text('Chuỗi dài nhất: ${bestStreak(days)} ngày'),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 6; i >= 0; i--)
                Builder(
                  builder: (_) {
                    final d = today.subtract(Duration(days: i));
                    final done = days.contains(d);
                    return Column(
                      children: [
                        Text(
                          weekday[d.weekday - 1],
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: done
                              ? AppColors.primaryGreen
                              : AppColors.lightMint,
                          child: Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: done
                                  ? AppColors.white
                                  : AppColors.textMuted,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Mỗi ngày hoàn thành ít nhất một phiên luyện nói hoặc một bài ôn '
            'tập để giữ chuỗi.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontSize: 13),
          ),
        ],
      ),
    ),
  );
}
