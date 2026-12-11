import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

const _callStatus = {
  'ok': 'Thành công',
  'retry': 'Thử lại',
  'timeout': 'Hết thời gian',
  'invalid_json': 'JSON lỗi',
};

/// ADM-06 Theo dõi AI (UR-24): độ trễ p50/p95, tỉ lệ lỗi, token, chi phí theo
/// mô hình; bảng lần gọi gần đây; xuất CSV.
class AiMonitorPage extends StatelessWidget {
  final AdminStore store;
  const AiMonitorPage({super.key, required this.store});

  /// ponytail: bản mẫu hiện nội dung CSV để sao chép; backend sẽ có
  /// `GET /admin/llm-calls.csv` và nút này thành liên kết tải tệp.
  Future<void> _export(BuildContext context) async {
    final csv = store.callsCsv();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xuất CSV – llm_calls'),
        content: SizedBox(
          width: 720,
          height: 380,
          child: SingleChildScrollView(
            child: SelectableText(
              csv,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
          FilledButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: csv));
              Navigator.pop(ctx);
              showToast(
                context,
                'Đã sao chép ${store.recentCalls.length} dòng CSV',
              );
            },
            icon: const Icon(Icons.copy),
            label: const Text('Sao chép'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    return AdminPage(
      children: [
        AdminPageHeader(
          'Theo dõi AI',
          subtitle:
              '30 ngày qua · mỗi lượt nói gọi 2 lần LLM (nhập vai + phân tích)',
          actions: [
            OutlinedButton.icon(
              onPressed: () => _export(context),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Xuất CSV'),
            ),
          ],
        ),
        ResponsiveGrid(
          minWidth: 320,
          children: [
            for (final m in store.stats) _ModelCard(stats: m, store: store),
          ],
        ),
        const SizedBox(height: 16),
        AdminCard(
          title: 'Chi tiết theo mô hình',
          child: AdminTable(
            columns: const [
              'Mô hình',
              'Lần gọi',
              'p50 (ms)',
              'p95 (ms)',
              'Lỗi',
              'Hết thời gian',
              'JSON lỗi',
              'Token vào',
              'Token ra',
              'Chi phí (USD)',
              'USD / 1.000 lượt',
            ],
            numericColumns: const {1, 2, 3, 4, 5, 6, 7, 8, 9, 10},
            rows: [
              for (final m in store.stats)
                DataRow(
                  cells: [
                    DataCell(Text(modelById(m.modelId).name)),
                    DataCell(Text(fmtInt(m.calls))),
                    DataCell(Text(fmtInt(m.p50Ms))),
                    DataCell(Text(fmtInt(m.p95Ms))),
                    DataCell(Text('${m.errors}')),
                    DataCell(Text('${m.timeouts}')),
                    DataCell(Text('${m.invalidJson}')),
                    DataCell(Text(fmtInt(m.tokensIn))),
                    DataCell(Text(fmtInt(m.tokensOut))),
                    DataCell(Text(m.costUsd.toStringAsFixed(2))),
                    DataCell(Text(m.costPer1000Turns.toStringAsFixed(2))),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AdminCard(
          title: 'Lần gọi gần đây',
          trailing: Text(
            '${store.recentCalls.length} dòng mới nhất',
            style: small,
          ),
          child: AdminTable(
            columns: const [
              'Thời gian',
              'Mô hình',
              'Loại',
              'Độ trễ (ms)',
              'Token vào / ra',
              'Chi phí (USD)',
              'Kết quả',
            ],
            numericColumns: const {3, 5},
            rows: [
              for (final c in store.recentCalls)
                DataRow(
                  cells: [
                    DataCell(Text(fmtDateTime(c.at))),
                    DataCell(Text(modelById(c.modelId).name)),
                    DataCell(
                      Text(c.kind == 'roleplay' ? 'Nhập vai' : 'Phân tích'),
                    ),
                    DataCell(Text(fmtInt(c.latencyMs))),
                    DataCell(Text('${c.tokensIn} / ${c.tokensOut}')),
                    DataCell(Text(c.costUsd.toStringAsFixed(5))),
                    DataCell(switch (c.status) {
                      'ok' => StatusBadge(
                        _callStatus[c.status]!,
                        icon: Icons.check,
                      ),
                      'retry' => StatusBadge.warn(
                        _callStatus[c.status]!,
                        icon: Icons.refresh,
                      ),
                      _ => StatusBadge.danger(
                        _callStatus[c.status]!,
                        icon: Icons.error_outline,
                      ),
                    }),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ModelCard extends StatelessWidget {
  final LlmStats stats;
  final AdminStore store;
  const _ModelCard({required this.stats, required this.store});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final model = modelById(stats.modelId);
    final role = store.primaryModel == model.id
        ? const StatusBadge('Mô hình chính', icon: Icons.star_outline)
        : StatusBadge(
            'Dự phòng ${store.fallbackOrder.indexOf(model.id) + 1}',
            fg: AppColors.textMuted,
            bg: adminCanvas,
          );
    Widget metric(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.bodySmall),
          Text(value, style: t.titleMedium),
        ],
      ),
    );
    final rate = stats.errorRate * 100;
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(model.name, style: t.titleMedium),
                    Text(model.provider, style: t.bodySmall),
                  ],
                ),
              ),
              role,
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              metric('p50', '${fmtInt(stats.p50Ms)} ms'),
              metric('p95', '${fmtInt(stats.p95Ms)} ms'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              metric('Tỉ lệ lỗi', '${rate.toStringAsFixed(1)}%'),
              metric(
                'USD / 1.000 lượt',
                stats.costPer1000Turns.toStringAsFixed(2),
              ),
            ],
          ),
          if (rate >= 1) ...[
            const SizedBox(height: 12),
            const StatusBadge.warn(
              'Tỉ lệ lỗi từ 1% trở lên',
              icon: Icons.warning_amber,
            ),
          ],
        ],
      ),
    );
  }
}

/// ADM-07 Cấu hình mô hình (UR-25): mô hình chính, thứ tự dự phòng, thời gian
/// chờ, nhiệt độ. Lưu xong áp dụng cho lượt luyện kế tiếp.
class ModelConfigPage extends StatefulWidget {
  final AdminStore store;
  const ModelConfigPage({super.key, required this.store});

  @override
  State<ModelConfigPage> createState() => _ModelConfigPageState();
}

class _ModelConfigPageState extends State<ModelConfigPage> {
  late String _primary = widget.store.primaryModel;
  late List<String> _fallback = List.of(widget.store.fallbackOrder);
  late double _timeout = widget.store.timeoutSeconds.toDouble();
  late double _temp = widget.store.temperature;

  void _setPrimary(String id) => setState(() {
    // Mô hình chính bỏ khỏi danh sách dự phòng, mô hình chính cũ vào đầu.
    _fallback = [_primary, ..._fallback.where((m) => m != id && m != _primary)];
    _primary = id;
  });

  bool get _dirty =>
      _primary != widget.store.primaryModel ||
      _fallback.join() != widget.store.fallbackOrder.join() ||
      _timeout.round() != widget.store.timeoutSeconds ||
      _temp != widget.store.temperature;

  Future<void> _save() async {
    final ok = await confirmAction(
      context,
      title: 'Áp dụng cấu hình mới?',
      message:
          'Các lượt luyện kế tiếp sẽ gọi ${modelById(_primary).name} trước. '
          'Lượt đang xử lý không bị ảnh hưởng.',
      confirmLabel: 'Áp dụng',
    );
    if (!ok) return;
    widget.store.saveModelConfig(
      primary: _primary,
      fallback: _fallback,
      timeout: _timeout.round(),
      temp: _temp,
    );
    if (mounted) showToast(context, 'Đã lưu cấu hình mô hình');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final chain = [_primary, ..._fallback].map((m) => modelById(m).name);
    return AdminPage(
      children: [
        AdminPageHeader(
          'Cấu hình mô hình',
          subtitle: 'Đổi mô hình không cần sửa mã nguồn',
          actions: [
            OutlinedButton(
              onPressed: _dirty
                  ? () => setState(() {
                      _primary = widget.store.primaryModel;
                      _fallback = List.of(widget.store.fallbackOrder);
                      _timeout = widget.store.timeoutSeconds.toDouble();
                      _temp = widget.store.temperature;
                    })
                  : null,
              child: const Text('Hoàn tác'),
            ),
            FilledButton(
              onPressed: _dirty ? _save : null,
              child: const Text('Lưu cấu hình'),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, c) {
            final left = Column(
              children: [
                AdminCard(
                  title: 'Mô hình chính',
                  child: RadioGroup<String>(
                    groupValue: _primary,
                    onChanged: (v) => _setPrimary(v!),
                    child: Column(
                      children: [
                        for (final m in llmModels)
                          RadioListTile<String>(
                            value: m.id,
                            contentPadding: EdgeInsets.zero,
                            title: Text(m.name),
                            subtitle: Text(m.provider),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AdminCard(
                  title: 'Thứ tự dự phòng',
                  trailing: Text('Kéo để đổi thứ tự', style: t.bodySmall),
                  child: ReorderableListView(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    physics: const NeverScrollableScrollPhysics(),
                    onReorder: (from, to) => setState(() {
                      if (to > from) to--;
                      _fallback.insert(to, _fallback.removeAt(from));
                    }),
                    children: [
                      for (var i = 0; i < _fallback.length; i++)
                        ListTile(
                          key: ValueKey(_fallback[i]),
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 14,
                            backgroundColor: AppColors.lightMint,
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ),
                          title: Text(modelById(_fallback[i]).name),
                          trailing: ReorderableDragStartListener(
                            index: i,
                            child: const Icon(Icons.drag_indicator),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
            final right = Column(
              children: [
                AdminCard(
                  title: 'Gọi và thử lại',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Thời gian chờ mỗi lần gọi: ${_timeout.round()} giây',
                        style: t.bodyLarge,
                      ),
                      Slider(
                        value: _timeout,
                        min: 5,
                        max: 30,
                        divisions: 25,
                        label: '${_timeout.round()} giây',
                        onChanged: (v) => setState(() => _timeout = v),
                      ),
                      Text(
                        'Nhiệt độ (temperature): ${_temp.toStringAsFixed(1)}',
                        style: t.bodyLarge,
                      ),
                      Slider(
                        value: _temp,
                        max: 1,
                        divisions: 10,
                        label: _temp.toStringAsFixed(1),
                        onChanged: (v) => setState(() => _temp = v),
                      ),
                      Text(
                        'Thử lại tối đa ${AdminStore.maxRetries} lần, rồi chuyển '
                        'mô hình dự phòng. Hết dự phòng thì báo lỗi cho người '
                        'học, không trả kết quả giả.',
                        style: t.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AdminCard(
                  title: 'Chuỗi gọi khi lỗi',
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 8,
                    children: [
                      for (final (i, name) in chain.indexed) ...[
                        if (i > 0)
                          const Icon(
                            Icons.arrow_forward,
                            size: 16,
                            color: AppColors.textMuted,
                          ),
                        i == 0
                            ? StatusBadge(name, icon: Icons.star_outline)
                            : StatusBadge(
                                name,
                                fg: AppColors.darkGreen,
                                bg: adminCanvas,
                              ),
                      ],
                      const Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                      const StatusBadge.danger(
                        'Báo lỗi trung thực',
                        icon: Icons.error_outline,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3D6),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.privacy_tip_outlined,
                        color: Color(0xFF8A5A00),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Dữ liệu người dùng thật chỉ được gửi tới mô hình có '
                          'cam kết không dùng dữ liệu để huấn luyện (hiện là '
                          'Gemini gói trả phí). GPT và Claude chỉ dùng cho dữ '
                          'liệu thử nghiệm khi chưa ký điều khoản tương đương.',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
            if (c.maxWidth < 900) {
              return Column(
                children: [left, const SizedBox(height: 16), right],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: left),
                const SizedBox(width: 16),
                Expanded(child: right),
              ],
            );
          },
        ),
      ],
    );
  }
}
