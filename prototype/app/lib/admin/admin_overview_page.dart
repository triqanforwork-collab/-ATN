import 'package:flutter/material.dart';

import '../models/labels.dart';
import '../screens/common_widgets.dart';
import 'admin_api.dart';
import 'admin_people_pages.dart';
import 'admin_widgets.dart';

/// ADM-02 Tổng quan (UR-22): số người dùng, số phiên, tỉ lệ hai chế độ phản
/// hồi, nhóm lỗi ngữ pháp phổ biến, phiên có góp ý bị đánh dấu sai.
class OverviewPage extends StatefulWidget {
  final AdminApi api;
  const OverviewPage({super.key, required this.api});

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  /// Phiên đang mở từ khối "Cần xem lại".
  int? _open;

  @override
  Widget build(BuildContext context) => switch (_open) {
    null => _overview(),
    final id => SessionDetailView(
      api: widget.api,
      id: id,
      onBack: () => setState(() => _open = null),
    ),
  };

  Widget _overview() => AdminLoader(
    load: widget.api.overview,
    builder: (context, o, reload) => AdminPage(
      children: [
        AdminPageHeader(
          'Tổng quan',
          subtitle: 'Số liệu đến ngày ${fmtDate(o.days.last.$1)}',
          actions: [
            IconButton(
              tooltip: 'Tải lại',
              onPressed: reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        ResponsiveGrid(
          children: [
            StatTile(
              icon: Icons.group_outlined,
              label: 'Người dùng',
              value: fmtInt(o.users),
              note: '${fmtInt(o.activeUsers)} đang hoạt động',
            ),
            StatTile(
              icon: Icons.record_voice_over_outlined,
              label: 'Phiên luyện',
              value: fmtInt(o.sessions),
              note: '${fmtInt(o.sessions7Days)} phiên trong 7 ngày qua',
            ),
            StatTile(
              icon: Icons.forum_outlined,
              label: 'Tình huống đang mở',
              value: fmtInt(o.visibleScenarios),
              note: 'Người học chọn được',
            ),
            StatTile(
              icon: Icons.payments_outlined,
              label: 'Chi phí AI 30 ngày',
              value: fmtUsd(o.aiCostUsd),
              note: 'Mọi mô hình cộng lại',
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
                values: [for (final (_, count) in o.days) count],
                labels: [
                  for (final (d, _) in o.days) fmtDate(d).substring(0, 5),
                ],
                unit: 'phiên',
              ),
            );
            final side = Column(
              children: [
                AdminCard(
                  title: 'Chế độ phản hồi người học chọn',
                  child: _modes(o.practice, o.simulation),
                ),
                const SizedBox(height: 16),
                AdminCard(title: 'Cần xem lại', child: _review(o)),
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
          child: o.errors.isEmpty
              ? const Text('Chưa ghi nhận lỗi nào.')
              : Column(
                  children: [
                    for (final (type, count) in o.errors)
                      ValueBar(
                        label: Labels.errorType(type),
                        value: count,
                        max: o.errors.first.$2,
                      ),
                  ],
                ),
        ),
      ],
    ),
  );

  Widget _review(Overview o) => o.flagged.isEmpty
      ? const Text('Chưa có góp ý nào bị đánh dấu là sai.')
      : Column(
          children: [
            for (final f in o.flagged)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.flag_outlined,
                  color: Color(0xFF8A5A00),
                ),
                title: Text('${f.user} · ${f.scenario}'),
                subtitle: Text('${f.turns} lượt bị đánh dấu'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => setState(() => _open = f.sessionId),
              ),
          ],
        );

  Widget _modes(int practice, int simulation) {
    final total = practice + simulation;
    if (total == 0) return const Text('Chưa có phiên luyện nào.');
    final left = (practice * 100 / total).round();
    return ShareBar(
      leftLabel: 'Luyện tập',
      left: left,
      rightLabel: 'Mô phỏng thực tế',
      right: 100 - left,
    );
  }
}
