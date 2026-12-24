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
    final recs = [
      for (final r in data.profile.recommendations)
        if (byId[r.scenarioId] != null) (byId[r.scenarioId]!, r.reasonVi),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        ScreenHeader(
          'Hôm nay luyện gì?',
          subtitle: 'Chào $name!',
          // Bộ đếm chuỗi ngày học; bấm để xem lịch 7 ngày.
          trailing: StatPill(
            '${data.streak}',
            icon: Icons.local_fire_department,
            iconColor: AppColors.streakOrange,
            tooltip: 'Chuỗi ngày học',
            onTap: () => showStreakSheet(context, _repo),
          ),
        ),
        if (_repo.isNewUser)
          ..._newUserSections(data)
        else ...[
          // Gợi ý số 1 thành thẻ chính, kèm lý do (cá nhân hóa có lý do).
          if (recs.isNotEmpty)
            _RecommendationHero(
              scenario: recs.first.$1,
              reason: recs.first.$2,
              onTap: () => _openScenario(recs.first.$1),
            ),
          _StatsRow(survey: survey, sessions: data.profile.history.length),
          if (recs.length > 1)
            SectionGroup(
              title: 'Gợi ý khác',
              children: [
                for (final (s, reason) in recs.skip(1))
                  GroupTile(
                    leading: _ScenarioIcon(s),
                    title: s.titleVi,
                    subtitle: '${s.level} · $reason',
                    onTap: () => _openScenario(s),
                  ),
              ],
            ),
          SectionGroup(
            title: 'Lỗi bạn hay gặp',
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
            children: [
              for (final e in data.profile.errorProfile.take(3))
                ValueBar(
                  label: Labels.errorType(e.type),
                  value: e.count,
                  max: data.profile.errorProfile.first.count,
                  trackColor: AppColors.white,
                ),
            ],
          ),
        ],
        // Tối đa 3 viên; "Tất cả" mở danh sách đủ, để trang không dài ra khi
        // thêm tình huống.
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 0, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Tình huống luyện nói',
                  style: textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => _AllScenariosScreen(
                      scenarios: data.scenarios,
                      onOpen: _openScenario,
                    ),
                  ),
                ),
                child: Text('Tất cả (${data.scenarios.length})'),
              ),
            ],
          ),
        ),
        for (final s in data.scenarios.take(3))
          ScenarioPill(s, onTap: () => _openScenario(s)),
        const SizedBox(height: 8),
        Text(
          'Gợi ý dựa trên trình độ, mục tiêu và lỗi bạn hay mắc.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall,
        ),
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
      _RecommendationHero(
        scenario: pick,
        reason:
            'Hợp mục tiêu ${Labels.goal(survey.goal).toLowerCase()} và '
            'trình độ ${survey.level} bạn chọn trong khảo sát.',
        onTap: () => _openScenario(pick),
      ),
      _StatsRow(survey: survey, sessions: 0),
      const SectionGroup(
        title: 'Lỗi hay gặp',
        children: [
          EmptyState(
            title: 'Chưa có hồ sơ lỗi',
            message:
                'Sau phiên luyện đầu tiên, WeeSay sẽ ghi lại các lỗi bạn '
                'hay mắc để gợi ý bài phù hợp.',
          ),
        ],
      ),
    ];
  }
}

/// Thẻ chính trang chủ: tình huống gợi ý số 1, lý do và nút "Luyện ngay".
class _RecommendationHero extends StatelessWidget {
  final Scenario scenario;
  final String reason;
  final VoidCallback onTap;

  const _RecommendationHero({
    required this.scenario,
    required this.reason,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return HeroCard(
      eyebrow: 'Gợi ý cho bạn · ${scenario.level}',
      title: scenario.titleVi,
      body: 'Vì sao gợi ý: $reason',
      actionLabel: 'Luyện ngay',
      onAction: onTap,
    );
  }
}

/// Hàng viên thông số dưới thẻ chính.
class _StatsRow extends StatelessWidget {
  final SurveyResult survey;
  final int sessions;

  const _StatsRow({required this.survey, required this.sessions});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          StatPill(survey.level, icon: Icons.school_outlined),
          StatPill(
            '${survey.minutesPerDay} phút/ngày',
            icon: Icons.timer_outlined,
          ),
          StatPill('$sessions phiên', icon: Icons.forum_outlined),
        ],
      ),
    );
  }
}

/// Biểu tượng theo chủ đề tình huống; chưa khớp thì theo mục tiêu.
IconData _scenarioIcon(Scenario s) {
  const byTopic = {
    'restaurant': Icons.restaurant_menu,
    'hotel': Icons.hotel_outlined,
    'airport': Icons.flight_takeoff,
    'luggage': Icons.luggage_outlined,
    'directions': Icons.directions_outlined,
    'interview': Icons.badge_outlined,
    'salary': Icons.payments_outlined,
    'weekend': Icons.local_cafe_outlined,
    'schedule': Icons.event_outlined,
    'complaint': Icons.support_agent,
    'meeting': Icons.groups_outlined,
    'shopping': Icons.shopping_bag_outlined,
    'doctor': Icons.medical_services_outlined,
    'phone': Icons.phone_in_talk_outlined,
  };
  for (final e in byTopic.entries) {
    if (s.id.contains(e.key)) return e.value;
  }
  return switch (s.goal) {
    'travel' => Icons.flight_takeoff,
    'interview' => Icons.badge_outlined,
    'work' => Icons.business_center_outlined,
    _ => Icons.chat_bubble_outline,
  };
}

/// Ô biểu tượng trắng nhỏ cho dòng "Gợi ý khác".
class _ScenarioIcon extends StatelessWidget {
  final Scenario scenario;
  const _ScenarioIcon(this.scenario);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        _scenarioIcon(scenario),
        color: AppColors.primaryGreen,
        size: 22,
      ),
    );
  }
}

/// Một tình huống dạng viên thuốc: màu theo trình độ, biểu tượng theo chủ đề.
class ScenarioPill extends StatelessWidget {
  final Scenario scenario;
  final VoidCallback onTap;
  const ScenarioPill(this.scenario, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = scenario;
    return LevelPill(
      level: s.level,
      icon: _scenarioIcon(s),
      title: s.titleVi,
      subtitle:
          '${s.level} · ${s.milestones.length} mốc · '
          '${s.targetVocab.length} từ mục tiêu',
      onTap: onTap,
    );
  }
}

/// Danh sách đủ các tình huống, mở từ nút "Tất cả" (HOME-03).
class _AllScenariosScreen extends StatelessWidget {
  final List<Scenario> scenarios;
  final void Function(Scenario) onOpen;
  const _AllScenariosScreen({required this.scenarios, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tất cả tình huống')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          for (final s in scenarios) ScenarioPill(s, onTap: () => onOpen(s)),
        ],
      ),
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

/// Bottom sheet chuỗi ngày học (ACC-05): chuỗi hiện tại, dài nhất, lịch 7 ngày.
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
            color: AppColors.streakOrange,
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
