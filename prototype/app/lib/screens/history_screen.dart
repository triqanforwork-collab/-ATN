import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/scenario.dart';
import '../models/user_profile.dart';
import 'common_widgets.dart';

/// Lịch sử luyện tập (ACC-01) và trạng thái chưa có phiên (ACC-01a). UR-19.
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
      child: FutureBuilder<(UserProfile, List<Scenario>)>(
        future: _load(),
        builder: (context, snapshot) {
          final title = Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'Lịch sử luyện tập',
              style: textTheme.headlineMedium?.copyWith(fontSize: 24),
            ),
          );
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (profile, scenarios) = snapshot.data!;
          final titles = {for (final s in scenarios) s.id: s.titleVi};

          if (repository.isNewUser || profile.history.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                title,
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

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              title,
              const SectionTitle('Xu hướng lỗi · 4 tuần gần đây'),
              for (final t in profile.errorTrend)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(Labels.errorType(t.type)),
                  subtitle: Text('${t.from} → ${t.to}'),
                  trailing: Text(
                    t.to < t.from
                        ? 'giảm ${t.from - t.to}'
                        : t.to > t.from
                        ? 'tăng ${t.to - t.from}'
                        : 'giữ nguyên',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: t.to < t.from
                          ? AppColors.primaryGreen
                          : t.to > t.from
                          ? AppColors.errorRed
                          : AppColors.textMuted,
                    ),
                  ),
                ),
              const SectionTitle('Các phiên đã luyện'),
              for (final h in profile.history)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CardBox(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                titles[h.scenarioId] ?? h.scenarioId,
                                style: textTheme.titleMedium,
                              ),
                              Text(
                                '${Labels.date(h.date)} · ${Labels.mode(h.mode)}',
                                style: textTheme.bodyMedium?.copyWith(
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            Text(
                              '${h.avgScore}',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                            const Text('điểm', style: TextStyle(fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
