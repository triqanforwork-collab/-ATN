import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/api.dart';
import '../data/mock_repository.dart';
import '../models/scenario.dart';
import 'common_widgets.dart';
import 'consent_screen.dart';
import 'conversation_screen.dart';

/// Chi tiết tình huống và chọn chế độ (PRAC-01, UR-11 · UR-12).
///
/// Trả về `true` khi người học đi hết tới tổng kết và bấm "Về trang chủ".
class ScenarioDetailScreen extends StatefulWidget {
  final MockRepository repository;
  final String scenarioId;

  const ScenarioDetailScreen({
    super.key,
    required this.repository,
    required this.scenarioId,
  });

  @override
  State<ScenarioDetailScreen> createState() => _ScenarioDetailScreenState();
}

class _ScenarioDetailScreenState extends State<ScenarioDetailScreen> {
  // Chế độ mặc định lấy từ Cài đặt, người học vẫn đổi được ở đây.
  late PracticeMode _mode = widget.repository.defaultMode;
  late Future<Scenario> _scenario = _load();

  Future<Scenario> _load() => widget.repository.getScenario(widget.scenarioId);

  Future<void> _start(Scenario scenario) async {
    final repo = widget.repository;
    final nav = Navigator.of(context);
    // Lần đầu: phải đồng ý xử lý dữ liệu (PRAC-02) mới được luyện.
    if (!repo.consentGiven) {
      final agreed = await nav.push<bool>(
        MaterialPageRoute(builder: (_) => ConsentScreen(repository: repo)),
      );
      if (agreed != true) return;
    }
    bool? goHome;
    do {
      goHome = await nav.push<bool>(
        MaterialPageRoute(
          builder: (_) => ConversationScreen(
            repository: repo,
            scenario: scenario,
            mode: _mode,
          ),
        ),
      );
    } while (goHome == false && mounted); // bấm "Luyện lại" ở màn tổng kết
    if (goHome == true && mounted) nav.pop(true);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Scenario>(
    future: _scenario,
    builder: (context, snapshot) => switch (snapshot) {
      AsyncSnapshot(:final data?) => _content(data),
      AsyncSnapshot(:final error?) => Scaffold(
        appBar: AppBar(title: const Text('Chi tiết tình huống')),
        body: Center(
          child: EmptyState(
            title: 'Chưa mở được tình huống',
            message: error is ApiException
                ? error.message
                : 'Bạn thử lại sau nhé.',
            actionLabel: 'Thử lại',
            onAction: () => setState(() {
              _scenario = _load();
            }),
          ),
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(title: const Text('Chi tiết tình huống')),
        body: const Center(child: CircularProgressIndicator()),
      ),
    },
  );

  Widget _content(Scenario s) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết tình huống')),
      // Nút "Bắt đầu" ghim ở đáy để không phải cuộn mới thấy (rà soát 10/12).
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton(
          onPressed: () => _start(s),
          child: const Text('Bắt đầu'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        children: [
          HeroCard(
            eyebrow: 'Tình huống · ${s.level}',
            title: s.titleVi,
            body: '${s.titleEn}. ${s.descriptionVi}',
            extra: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  Expanded(
                    child: _RoleBox(label: 'Vai của AI', role: s.aiRole),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _RoleBox(label: 'Vai của bạn', role: s.userRole),
                  ),
                ],
              ),
            ),
          ),
          SectionGroup(
            title: 'Các mốc cần đạt (${s.milestones.length})',
            children: [
              for (final (i, m) in s.milestones.indexed)
                GroupTile(
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.white,
                    child: Text(
                      '${i + 1}',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ),
                  title: m.descriptionVi,
                ),
            ],
          ),
          SectionGroup(
            title: 'Từ vựng mục tiêu',
            padding: const EdgeInsets.all(12),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final v in s.targetVocab) TagChip(v)],
              ),
            ],
          ),
          SectionGroup(
            title: 'Chọn chế độ',
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            children: [
              OptionCard(
                title: 'Chế độ luyện tập',
                subtitle: 'Sau mỗi câu hiện chấm ✓/!, bấm để xem góp ý.',
                selected: _mode == PracticeMode.practice,
                onTap: () => setState(() => _mode = PracticeMode.practice),
              ),
              OptionCard(
                title: 'Chế độ mô phỏng thực tế',
                subtitle: 'Không hiện góp ý khi đang nói, xem lại ở cuối.',
                selected: _mode == PracticeMode.simulation,
                onTap: () => setState(() => _mode = PracticeMode.simulation),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoleBox extends StatelessWidget {
  final String label;
  final String role;

  const _RoleBox({required this.label, required this.role});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.bodySmall),
          Text(role, style: t.titleMedium),
        ],
      ),
    );
  }
}
