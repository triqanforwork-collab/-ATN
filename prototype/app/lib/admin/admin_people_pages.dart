import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/labels.dart';
import '../models/session.dart';
import '../screens/common_widgets.dart';
import 'admin_api.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

const _providerLabels = {
  'email': 'Email',
  'phone': 'Số điện thoại',
  'google': 'Google',
};

/// ADM-04 Quản lý người dùng (UR-21): tìm, lọc, khóa/mở khóa, xóa.
class UsersPage extends StatefulWidget {
  final AdminApi api;
  const UsersPage({super.key, required this.api});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  String _query = '';
  String? _level;
  String? _status;
  int _page = 1;

  /// Đổi bộ lọc thì xem lại từ trang đầu.
  void _filter(VoidCallback change) => setState(() {
    change();
    _page = 1;
  });

  Future<void> _toggleLock(AdminUser u, VoidCallback reload) async {
    final ok = await confirmAction(
      context,
      title: u.locked ? 'Mở khóa tài khoản?' : 'Khóa tài khoản?',
      message: u.locked
          ? '${u.name} sẽ đăng nhập lại được.'
          : '${u.name} bị đăng xuất ngay và không đăng nhập được cho đến khi mở '
                'khóa. Dữ liệu vẫn giữ nguyên.',
      confirmLabel: u.locked ? 'Mở khóa' : 'Khóa',
      danger: !u.locked,
    );
    if (!ok || !mounted) return;
    await runAction(
      context,
      () => widget.api.setUserLocked(u.id, !u.locked),
      u.locked ? 'Đã mở khóa ${u.name}' : 'Đã khóa ${u.name}',
    );
    reload();
  }

  Future<void> _delete(AdminUser u, VoidCallback reload) async {
    final ok = await confirmAction(
      context,
      title: 'Xóa tài khoản vĩnh viễn?',
      message:
          'Xóa ${u.name} cùng toàn bộ phiên luyện, bản ghi âm và hồ sơ lỗi. '
          'Không khôi phục được. Chỉ làm khi người dùng yêu cầu xóa dữ liệu.',
      confirmLabel: 'Xóa vĩnh viễn',
      danger: true,
    );
    if (!ok || !mounted) return;
    await runAction(
      context,
      () => widget.api.deleteUser(u.id),
      'Đã xóa tài khoản ${u.name}',
    );
    reload();
  }

  @override
  Widget build(BuildContext context) => AdminPage(
    children: [
      const AdminPageHeader('Người dùng', subtitle: 'Tài khoản người học'),
      AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 340,
                  child: SearchBox(
                    hint: 'Tìm theo tên, email hoặc số điện thoại',
                    onSearch: (v) => _filter(() => _query = v),
                  ),
                ),
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<String?>(
                    initialValue: _level,
                    decoration: const InputDecoration(labelText: 'Trình độ'),
                    items: [
                      const DropdownMenuItem(child: Text('Tất cả')),
                      for (final l in const ['A2', 'B1', 'B2'])
                        DropdownMenuItem(value: l, child: Text(l)),
                    ],
                    onChanged: (v) => _filter(() => _level = v),
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String?>(
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'Trạng thái'),
                    items: const [
                      DropdownMenuItem(child: Text('Tất cả')),
                      DropdownMenuItem(
                        value: 'active',
                        child: Text('Hoạt động'),
                      ),
                      DropdownMenuItem(value: 'locked', child: Text('Đã khóa')),
                    ],
                    onChanged: (v) => _filter(() => _status = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AdminLoader(
              watch: (_query, _level, _status, _page),
              load: () => widget.api.users(
                q: _query,
                level: _level,
                status: _status,
                page: _page,
              ),
              builder: _table,
            ),
          ],
        ),
      ),
    ],
  );

  Widget _table(
    BuildContext context,
    Paged<AdminUser> data,
    VoidCallback reload,
  ) {
    if (data.items.isEmpty) {
      return const EmptyState(
        title: 'Không tìm thấy người dùng',
        message: 'Thử bỏ bớt bộ lọc.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${fmtInt(data.total)} kết quả',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        AdminTable(
          columns: const [
            'Người dùng',
            'Đăng nhập bằng',
            'Trình độ',
            'Mục tiêu',
            'Số phiên',
            'Hoạt động gần nhất',
            'Trạng thái',
            '',
          ],
          numericColumns: const {4},
          rows: [
            for (final u in data.items)
              DataRow(
                cells: [
                  DataCell(TwoLineCell(u.name, u.contact)),
                  DataCell(Text(_providerLabels[u.provider] ?? u.provider)),
                  DataCell(
                    u.level == null
                        ? const Text('Chưa khảo sát')
                        : LevelBadge(u.level!),
                  ),
                  DataCell(Text(u.goal == null ? '–' : Labels.goal(u.goal!))),
                  DataCell(Text(fmtInt(u.sessions))),
                  DataCell(Text(fmtDate(u.lastActive))),
                  DataCell(
                    u.locked
                        ? const StatusBadge.danger(
                            'Đã khóa',
                            icon: Icons.lock_outline,
                          )
                        : const StatusBadge('Hoạt động', icon: Icons.check),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: u.locked ? 'Mở khóa' : 'Khóa',
                          onPressed: () => _toggleLock(u, reload),
                          icon: Icon(
                            u.locked
                                ? Icons.lock_open_outlined
                                : Icons.lock_outline,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Xóa tài khoản',
                          onPressed: () => _delete(u, reload),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.errorRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
        PagerBar(
          total: data.total,
          page: data.page,
          onPage: (p) => setState(() => _page = p),
        ),
      ],
    );
  }
}

/// ADM-05 Phiên luyện (UR-23): danh sách, bấm một dòng mở ADM-05a chi tiết.
class SessionsPage extends StatefulWidget {
  final AdminApi api;
  const SessionsPage({super.key, required this.api});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  int? _open;
  String? _mode;
  bool _flaggedOnly = false;
  int _page = 1;

  /// Đổi bộ lọc thì xem lại từ trang đầu.
  void _filter(VoidCallback change) => setState(() {
    change();
    _page = 1;
  });

  @override
  Widget build(BuildContext context) {
    if (_open case final id?) {
      return SessionDetailView(
        api: widget.api,
        id: id,
        onBack: () => setState(() => _open = null),
      );
    }
    return AdminPage(
      children: [
        const AdminPageHeader(
          'Phiên luyện',
          subtitle:
              'Bấm một phiên để xem từng lượt và kết quả phân tích thô của AI',
        ),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<String?>(
                    segments: const [
                      ButtonSegment(value: null, label: Text('Tất cả')),
                      ButtonSegment(
                        value: 'practice',
                        label: Text('Luyện tập'),
                      ),
                      ButtonSegment(
                        value: 'simulation',
                        label: Text('Mô phỏng thực tế'),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (v) => _filter(() => _mode = v.first),
                  ),
                  FilterChip(
                    avatar: const Icon(Icons.flag_outlined, size: 18),
                    label: const Text('Có lượt bị đánh dấu'),
                    selected: _flaggedOnly,
                    onSelected: (v) => _filter(() => _flaggedOnly = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AdminLoader(
                watch: (_mode, _flaggedOnly, _page),
                load: () => widget.api.sessions(
                  mode: _mode,
                  flagged: _flaggedOnly,
                  page: _page,
                ),
                builder: _table,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _table(
    BuildContext context,
    Paged<AdminSession> data,
    VoidCallback reload,
  ) {
    if (data.items.isEmpty) {
      return const EmptyState(
        title: 'Không có phiên phù hợp',
        message: 'Thử bỏ bớt bộ lọc.',
      );
    }
    return Column(
      children: [
        AdminTable(
          columns: const [
            'Mã',
            'Bắt đầu',
            'Người học',
            'Tình huống',
            'Chế độ',
            'Số lượt',
            'Điểm TB',
            'Mô hình đã chấm',
            'Đánh dấu',
          ],
          numericColumns: const {5, 6},
          rows: [
            for (final s in data.items)
              DataRow(
                onSelectChanged: (_) => setState(() => _open = s.id),
                cells: [
                  DataCell(Text('${s.id}')),
                  DataCell(Text(fmtDateTime(s.startedAt))),
                  DataCell(CellText(s.user)),
                  DataCell(CellText(s.scenario)),
                  DataCell(
                    Text(s.mode == 'practice' ? 'Luyện tập' : 'Mô phỏng'),
                  ),
                  DataCell(Text('${s.turns}')),
                  DataCell(Text('${s.score ?? '–'}')),
                  DataCell(CellText(_models(s.models))),
                  DataCell(
                    s.flagged == 0
                        ? const Text('–')
                        : StatusBadge.warn(
                            '${s.flagged} lượt',
                            icon: Icons.flag_outlined,
                          ),
                  ),
                ],
              ),
          ],
        ),
        PagerBar(
          total: data.total,
          page: data.page,
          onPage: (p) => setState(() => _page = p),
        ),
      ],
    );
  }
}

String _models(List<String> codes) =>
    codes.isEmpty ? '–' : codes.map((m) => modelById(m).name).join(', ');

/// ADM-05a Chi tiết phiên: từng lượt (câu người học, lời đáp AI, tóm tắt phân
/// tích, JSON thô), đánh dấu góp ý sai (UR-26).
class SessionDetailView extends StatelessWidget {
  final AdminApi api;
  final int id;
  final VoidCallback onBack;

  const SessionDetailView({
    super.key,
    required this.api,
    required this.id,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) => AdminPage(
    children: [
      // Nằm ngoài phần tải để tải hỏng vẫn quay lại được.
      AdminPageHeader('Phiên $id', onBack: onBack),
      AdminLoader(
        load: () => api.session(id),
        builder: (context, data, reload) {
          final s = data.session;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${s.user} · ${s.scenario} · ${Labels.mode(s.mode)} · '
                '${fmtDateTime(s.startedAt)}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  StatPill('${s.turns} lượt', icon: Icons.chat_outlined),
                  StatPill(
                    s.score == null ? 'Chưa có điểm' : 'Điểm TB ${s.score}',
                    icon: Icons.grade_outlined,
                  ),
                  if (s.models.isNotEmpty)
                    StatPill(_models(s.models), icon: Icons.memory),
                ],
              ),
              for (final t in data.turns) ...[
                const SizedBox(height: 12),
                _TurnCard(t, api: api, onChanged: reload),
              ],
            ],
          );
        },
      ),
    ],
  );
}

class _TurnCard extends StatelessWidget {
  final AdminTurn data;
  final AdminApi api;
  final VoidCallback onChanged;
  const _TurnCard(this.data, {required this.api, required this.onChanged});

  Future<void> _flag(BuildContext context) async {
    var note = '';
    var busy = false;
    final done = await showDialog<bool>(
      context: context,
      barrierDismissible: false, // bấm trượt ra ngoài không mất ghi chú
      builder: (_) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Đánh dấu góp ý sai'),
          content: SizedBox(
            width: 440,
            child: TextField(
              autofocus: true,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText:
                    'AI sai ở đâu? Ví dụ: bắt lỗi câu đúng, sửa sai nghĩa',
              ),
              onChanged: (v) => note = v,
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: dialogButtonStyle,
              onPressed: busy
                  ? null
                  : () async {
                      setState(() => busy = true);
                      final ok = await runAction(
                        context,
                        () => api.flagTurn(data.turn.id, note),
                        'Đã đánh dấu lượt ${data.no}',
                      );
                      if (!ctx.mounted) return;
                      // Hỏng thì giữ hộp thoại để không mất ghi chú vừa gõ.
                      if (ok) return closeSaved(ctx);
                      setState(() => busy = false);
                    },
              child: Text(busy ? 'Đang lưu…' : 'Đánh dấu'),
            ),
          ],
        ),
      ),
    );
    if (done ?? false) onChanged();
  }

  Future<void> _unflag(BuildContext context) async {
    await runAction(
      context,
      () => api.unflagTurn(data.turn.id),
      'Đã bỏ đánh dấu lượt ${data.no}',
    );
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final turn = data.turn;
    final f = turn.feedback;

    Widget line(String who, String text, {bool user = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 92, child: Text(who, style: t.labelMedium)),
          Expanded(
            child: Text(
              text,
              style: user
                  ? t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)
                  : t.bodyLarge,
            ),
          ),
        ],
      ),
    );

    return AdminCard(
      title: 'Lượt ${data.no}',
      trailing: f == null
          ? const StatusBadge.danger(
              'Chưa chấm được',
              icon: Icons.error_outline,
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                f.ok
                    ? const StatusBadge('Ổn', icon: Icons.check)
                    : const StatusBadge.warn(
                        'Có góp ý',
                        icon: Icons.priority_high,
                      ),
                const SizedBox(width: 8),
                data.flag == null
                    ? TextButton.icon(
                        onPressed: () => _flag(context),
                        icon: const Icon(Icons.flag_outlined),
                        label: const Text('Đánh dấu góp ý sai'),
                      )
                    : TextButton.icon(
                        onPressed: () => _unflag(context),
                        icon: const Icon(Icons.flag),
                        label: const Text('Bỏ đánh dấu'),
                      ),
              ],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (data.flag case final flag?)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3D6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${flag.by ?? 'Quản trị viên'} đánh dấu lúc '
                '${fmtDateTime(flag.at)}'
                '${flag.note == null ? '' : ': ${flag.note}'}',
              ),
            ),
          line('Người học', turn.userText, user: true),
          line('AI', turn.aiReply ?? 'Chưa trả lời được'),
          if (f != null) ..._feedback(context, f),
        ],
      ),
    );
  }

  List<Widget> _feedback(BuildContext context, TurnFeedback f) => [
    const SizedBox(height: 4),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        TagChip('Ngữ pháp: ${f.errors.length} lỗi'),
        TagChip('Ngữ cảnh: ${Labels.relevance[f.relevance] ?? f.relevance}'),
        TagChip(
          'Từ mục tiêu: '
          '${f.usedVocab.isEmpty ? 'chưa dùng từ nào' : f.usedVocab.join(', ')}',
        ),
        TagChip(switch (f.fluency) {
          null => 'Trôi chảy: câu quá ngắn để đo',
          final v =>
            'Trôi chảy: ${v.wordsPerMinute} từ/phút, '
                '${v.longPauses} lần ngừng dài',
        }),
        for (final e in f.errors)
          TagChip(
            '${e.span} → ${e.correction} (${Labels.errorType(e.type)})',
            filled: true,
          ),
      ],
    ),
    Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(
          'Kết quả phân tích thô (JSON)',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: SelectableText(
              const JsonEncoder.withIndent('  ').convert(data.raw),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                height: 1.45,
                color: AppColors.darkGreen,
              ),
            ),
          ),
        ],
      ),
    ),
  ];
}
