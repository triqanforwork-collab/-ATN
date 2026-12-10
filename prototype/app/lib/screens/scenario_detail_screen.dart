import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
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
  final Scenario scenario;

  const ScenarioDetailScreen({
    super.key,
    required this.repository,
    required this.scenario,
  });

  @override
  State<ScenarioDetailScreen> createState() => _ScenarioDetailScreenState();
}

class _ScenarioDetailScreenState extends State<ScenarioDetailScreen> {
  // Chế độ mặc định lấy từ Cài đặt, người học vẫn đổi được ở đây.
  late PracticeMode _mode = widget.repository.defaultMode;

  Future<void> _start() async {
    final repo = widget.repository;
    final nav = Navigator.of(context);
    // Lần đầu: phải đồng ý xử lý dữ liệu (PRAC-02) mới được luyện.
    if (!repo.consentGiven) {
      final agreed = await nav.push<bool>(
        MaterialPageRoute(builder: (_) => ConsentScreen(repository: repo)),
      );
      if (agreed != true) return;
    }
    final finished = await nav.push<bool>(
      MaterialPageRoute(
        builder: (_) => ConversationScreen(
          repository: repo,
          scenario: widget.scenario,
          mode: _mode,
        ),
      ),
    );
    if (finished == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scenario;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết tình huống')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            s.titleVi,
            style: textTheme.headlineMedium?.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [TagChip(s.level), TagChip(s.titleEn)]),
          const SizedBox(height: 12),
          Text(s.descriptionVi, style: textTheme.bodyMedium),
          const SizedBox(height: 16),
          Row(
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
          SectionTitle('Các mốc cần đạt (${s.milestones.length})'),
          for (final (i, m) in s.milestones.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '${i + 1}. ${m.descriptionVi}',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.darkGreen,
                ),
              ),
            ),
          const SectionTitle('Từ vựng mục tiêu'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final v in s.targetVocab) TagChip(v)],
          ),
          const SectionTitle('Chọn chế độ'),
          OptionCard(
            title: 'Chế độ luyện tập',
            subtitle: 'Sau mỗi câu hiện chấm xanh/vàng, bấm để xem góp ý.',
            selected: _mode == PracticeMode.practice,
            onTap: () => setState(() => _mode = PracticeMode.practice),
          ),
          OptionCard(
            title: 'Chế độ mô phỏng thực tế',
            subtitle: 'Không hiện góp ý khi đang nói, xem lại ở cuối.',
            selected: _mode == PracticeMode.simulation,
            onTap: () => setState(() => _mode = PracticeMode.simulation),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _start, child: const Text('Bắt đầu')),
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
    return CardBox(
      color: AppColors.lightMint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontSize: 12),
          ),
          Text(role, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
