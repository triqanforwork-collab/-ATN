import 'package:flutter/material.dart';

import '../models/labels.dart';
import '../screens/common_widgets.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

/// ADM-02 Tổng quan (UR-22): số người dùng, số phiên, tỉ lệ hai chế độ phản
/// hồi, nhóm lỗi ngữ pháp phổ biến; thêm phiên bị đánh dấu cần xem lại.
class OverviewPage extends StatelessWidget {
  final AdminStore store;
  const OverviewPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final s = store;
    final totalSessions = s.users.fold<int>(0, (a, u) => a + u.sessions);
    final last7 = s.sessionsPerDay.skip(7).fold<int>(0, (a, b) => a + b);
    final aiCost = s.stats.fold<double>(0, (a, m) => a + m.costUsd);
    final days = [
      for (var i = 13; i >= 0; i--)
        fmtDate(AdminStore.today.subtract(Duration(days: i))).substring(0, 5),
    ];
    final maxErr = s.topErrors.values.first;
    final flagged = s.sessions.where((x) => x.flaggedTurns.isNotEmpty).toList();
    final active = s.users.where((u) => u.status == AccountStatus.active);

    return AdminPage(
      children: [
        AdminPageHeader(
          'Tổng quan',
          subtitle: 'Số liệu đến ngày ${fmtDate(AdminStore.today)}',
        ),
        ResponsiveGrid(
          children: [
            StatTile(
              icon: Icons.group_outlined,
              label: 'Người dùng',
              value: fmtInt(s.users.length),
              note: '${active.length} đang hoạt động',
            ),
            StatTile(
              icon: Icons.record_voice_over_outlined,
              label: 'Phiên luyện',
              value: fmtInt(totalSessions),
              note: '$last7 phiên trong 7 ngày qua',
            ),
            StatTile(
              icon: Icons.forum_outlined,
              label: 'Tình huống đang mở',
              value: '${(s.scenarios?.length ?? 0) - s.hiddenScenarios.length}',
              note: 'Mục tiêu V1: 15 tình huống',
            ),
            StatTile(
              icon: Icons.payments_outlined,
              label: 'Chi phí AI 30 ngày',
              value: '\$${aiCost.toStringAsFixed(2)}',
              note: 'Tính từ bảng llm_calls',
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final chart = AdminCard(
              title: 'Phiên luyện 14 ngày qua',
              trailing: const StatusBadge('Hôm nay đậm màu'),
              child: MiniBarChart(
                values: s.sessionsPerDay,
                labels: days,
                unit: 'phiên',
              ),
            );
            final side = Column(
              children: [
                AdminCard(
                  title: 'Chế độ phản hồi người học chọn',
                  child: ShareBar(
                    leftLabel: 'Luyện tập',
                    left: s.modeShare['practice']!,
                    rightLabel: 'Mô phỏng thực tế',
                    right: s.modeShare['simulation']!,
                  ),
                ),
                const SizedBox(height: 16),
                AdminCard(
                  title: 'Cần xem lại',
                  child: flagged.isEmpty
                      ? const Text('Chưa có lượt nào bị đánh dấu góp ý sai.')
                      : Column(
                          children: [
                            for (final x in flagged)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  Icons.flag_outlined,
                                  color: Color(0xFF8A5A00),
                                ),
                                title: Text(
                                  '${x.userName} · ${s.scenarioTitle(x.scenarioId)}',
                                ),
                                subtitle: Text(
                                  '${x.flaggedTurns.length} lượt bị đánh dấu',
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            );
            if (c.maxWidth < 900) {
              return Column(
                children: [chart, const SizedBox(height: 16), side],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: chart),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: side),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        AdminCard(
          title: 'Nhóm lỗi ngữ pháp phổ biến nhất',
          trailing: const Text('số lần, 30 ngày'),
          child: Column(
            children: [
              for (final e in s.topErrors.entries)
                ValueBar(
                  label: Labels.errorType(e.key),
                  value: e.value,
                  max: maxErr,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
