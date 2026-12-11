import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../models/labels.dart';
import '../screens/common_widgets.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

const _providerLabels = {
  'email': 'Email',
  'phone': 'Số điện thoại',
  'google': 'Google',
};

/// ADM-04 Quản lý người dùng (UR-21): tìm, lọc, khóa/mở khóa, xóa.
class UsersPage extends StatefulWidget {
  final AdminStore store;
  const UsersPage({super.key, required this.store});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  String _query = '';
  String? _level;
  AccountStatus? _status;

  Future<void> _toggleLock(AdminUser u) async {
    final locking = u.status == AccountStatus.active;
    final ok = await confirmAction(
      context,
      title: locking ? 'Khóa tài khoản?' : 'Mở khóa tài khoản?',
      message: locking
          ? '${u.name} sẽ không đăng nhập được cho đến khi mở khóa. Dữ liệu vẫn giữ nguyên.'
          : '${u.name} sẽ đăng nhập lại được.',
      confirmLabel: locking ? 'Khóa' : 'Mở khóa',
      danger: locking,
    );
    if (ok) widget.store.toggleLock(u);
  }

  Future<void> _delete(AdminUser u) async {
    final ok = await confirmAction(
      context,
      title: 'Xóa tài khoản vĩnh viễn?',
      message:
          'Xóa ${u.name} cùng toàn bộ phiên luyện, bản ghi âm và hồ sơ lỗi. '
          'Không khôi phục được. Chỉ làm khi người dùng yêu cầu xóa dữ liệu.',
      confirmLabel: 'Xóa vĩnh viễn',
      danger: true,
    );
    if (!ok) return;
    widget.store.deleteUser(u);
    if (mounted) showToast(context, 'Đã xóa tài khoản ${u.name}');
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final list = widget.store.users
        .where(
          (u) =>
              (q.isEmpty ||
                  u.name.toLowerCase().contains(q) ||
                  u.contact.toLowerCase().contains(q)) &&
              (_level == null || u.level == _level) &&
              (_status == null || u.status == _status),
        )
        .toList();
    final small = Theme.of(context).textTheme.bodySmall;

    return AdminPage(
      children: [
        AdminPageHeader(
          'Người dùng',
          subtitle: '${widget.store.users.length} tài khoản người học',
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
                  SizedBox(
                    width: 340,
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Tìm theo tên, email hoặc số điện thoại',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (v) => setState(() => _query = v),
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
                      onChanged: (v) => setState(() => _level = v),
                    ),
                  ),
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<AccountStatus?>(
                      initialValue: _status,
                      decoration: const InputDecoration(
                        labelText: 'Trạng thái',
                      ),
                      items: const [
                        DropdownMenuItem(child: Text('Tất cả')),
                        DropdownMenuItem(
                          value: AccountStatus.active,
                          child: Text('Hoạt động'),
                        ),
                        DropdownMenuItem(
                          value: AccountStatus.locked,
                          child: Text('Đã khóa'),
                        ),
                      ],
                      onChanged: (v) => setState(() => _status = v),
                    ),
                  ),
                  Text('${list.length} kết quả', style: small),
                ],
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyState(
                  title: 'Không tìm thấy người dùng',
                  message: 'Thử bỏ bớt bộ lọc.',
                )
              else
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
                    for (final u in list)
                      DataRow(
                        cells: [
                          DataCell(
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(u.contact, style: small),
                              ],
                            ),
                          ),
                          DataCell(Text(_providerLabels[u.provider]!)),
                          DataCell(LevelBadge(u.level)),
                          DataCell(Text(Labels.goal(u.goal))),
                          DataCell(Text('${u.sessions}')),
                          DataCell(Text(fmtDate(u.lastActive))),
                          DataCell(
                            u.status == AccountStatus.active
                                ? const StatusBadge(
                                    'Hoạt động',
                                    icon: Icons.check,
                                  )
                                : const StatusBadge.danger(
                                    'Đã khóa',
                                    icon: Icons.lock_outline,
                                  ),
                          ),
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: u.status == AccountStatus.active
                                      ? 'Khóa'
                                      : 'Mở khóa',
                                  onPressed: () => _toggleLock(u),
                                  icon: Icon(
                                    u.status == AccountStatus.active
                                        ? Icons.lock_outline
                                        : Icons.lock_open_outlined,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Xóa tài khoản',
                                  onPressed: () => _delete(u),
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
            ],
          ),
        ),
      ],
    );
  }
}

/// ADM-05 Phiên luyện (UR-23): danh sách, bấm một dòng mở ADM-05a chi tiết.
class SessionsPage extends StatefulWidget {
  final AdminStore store;
  const SessionsPage({super.key, required this.store});

  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends State<SessionsPage> {
  AdminSession? _open;
  String? _mode;
  bool _flaggedOnly = false;

  @override
  Widget build(BuildContext context) {
    if (_open != null) {
      return SessionDetailView(
        store: widget.store,
        session: _open!,
        onBack: () => setState(() => _open = null),
      );
    }
    final store = widget.store;
    final list = store.sessions
        .where(
          (s) =>
              (_mode == null || s.mode == _mode) &&
              (!_flaggedOnly || s.flaggedTurns.isNotEmpty),
        )
        .toList();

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
                        label: Text('Mô phỏng'),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (v) => setState(() => _mode = v.first),
                  ),
                  FilterChip(
                    avatar: const Icon(Icons.flag_outlined, size: 18),
                    label: const Text('Có lượt bị đánh dấu'),
                    selected: _flaggedOnly,
                    onSelected: (v) => setState(() => _flaggedOnly = v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyState(
                  title: 'Không có phiên phù hợp',
                  message: 'Thử bỏ bớt bộ lọc.',
                )
              else
                AdminTable(
                  columns: const [
                    'Mã',
                    'Bắt đầu',
                    'Người học',
                    'Tình huống',
                    'Chế độ',
                    'Số lượt',
                    'Điểm TB',
                    'Mô hình',
                    'Đánh dấu',
                  ],
                  numericColumns: const {5, 6},
                  rows: [
                    for (final s in list)
                      DataRow(
                        onSelectChanged: (_) => setState(() => _open = s),
                        cells: [
                          DataCell(Text(s.id)),
                          DataCell(Text(fmtDateTime(s.startedAt))),
                          DataCell(Text(s.userName)),
                          DataCell(Text(store.scenarioTitle(s.scenarioId))),
                          DataCell(
                            Text(
                              s.mode == 'practice' ? 'Luyện tập' : 'Mô phỏng',
                            ),
                          ),
                          DataCell(Text('${s.turns}')),
                          DataCell(Text('${s.avgScore}')),
                          DataCell(Text(modelById(s.model).name)),
                          DataCell(
                            s.flaggedTurns.isEmpty
                                ? const Text('–')
                                : StatusBadge.warn(
                                    '${s.flaggedTurns.length} lượt',
                                    icon: Icons.flag_outlined,
                                  ),
                          ),
                        ],
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// ADM-05a Chi tiết phiên: từng lượt (câu người học, lời đáp AI, tóm tắt phân
/// tích, JSON thô), đánh dấu góp ý sai (UR-26).
///
/// ponytail: mọi phiên đều hiện nội dung của `mock_session.json` (một phiên
/// mẫu); backend trả lượt thật theo mã phiên.
class SessionDetailView extends StatefulWidget {
  final AdminStore store;
  final AdminSession session;
  final VoidCallback onBack;

  const SessionDetailView({
    super.key,
    required this.store,
    required this.session,
    required this.onBack,
  });

  @override
  State<SessionDetailView> createState() => _SessionDetailViewState();
}

class _SessionDetailViewState extends State<SessionDetailView> {
  late final Future<List<Map<String, dynamic>>> _turns = rootBundle
      .loadString('assets/mock/mock_session.json')
      .then(
        (raw) => List<Map<String, dynamic>>.from(
          (jsonDecode(raw) as Map<String, dynamic>)['turns'] as List,
        ),
      );

  Future<void> _flag(int turn) async {
    final s = widget.session;
    if (s.flaggedTurns.containsKey(turn)) {
      widget.store.flagTurn(s, turn, null);
      return;
    }
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đánh dấu góp ý sai'),
        content: SizedBox(
          width: 440,
          child: TextField(
            controller: note,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'AI sai ở đâu? Ví dụ: bắt lỗi câu đúng, sửa sai nghĩa',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Đánh dấu'),
          ),
        ],
      ),
    );
    final text = note.text.trim();
    note.dispose();
    if (ok ?? false) {
      widget.store.flagTurn(s, turn, text.isEmpty ? 'Không ghi chú' : text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final t = Theme.of(context).textTheme;
    return AdminPage(
      children: [
        AdminPageHeader(
          'Phiên ${s.id}',
          subtitle:
              '${s.userName} · ${widget.store.scenarioTitle(s.scenarioId)} · '
              '${Labels.mode(s.mode)} · ${fmtDateTime(s.startedAt)}',
          onBack: widget.onBack,
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            StatPill('${s.turns} lượt', icon: Icons.chat_outlined),
            StatPill('Điểm TB ${s.avgScore}', icon: Icons.grade_outlined),
            StatPill(modelById(s.model).name, icon: Icons.memory),
          ],
        ),
        const SizedBox(height: 16),
        FutureBuilder(
          future: _turns,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(
              children: [
                for (final turn in snap.data!) ...[
                  _TurnCard(
                    turn: turn,
                    flagNote: s.flaggedTurns[turn['index'] as int],
                    onFlag: () => _flag(turn['index'] as int),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  'Dữ liệu mẫu: chi tiết lấy từ phiên luyện mẫu của prototype.',
                  style: t.bodySmall,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TurnCard extends StatelessWidget {
  final Map<String, dynamic> turn;
  final String? flagNote;
  final VoidCallback onFlag;

  const _TurnCard({required this.turn, this.flagNote, required this.onFlag});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final a = turn['analysis'] as Map<String, dynamic>;
    final errors = (a['grammar'] as Map)['errors'] as List;
    final relevance = (a['relevance'] as Map)['label'] as String;
    final fluency = a['fluency'] as Map;
    final flagged = flagNote != null;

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
      title: 'Lượt ${turn['index']}',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          a['status'] == 'green'
              ? const StatusBadge('Ổn', icon: Icons.check)
              : const StatusBadge.warn('Có góp ý', icon: Icons.priority_high),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: onFlag,
            icon: Icon(flagged ? Icons.flag : Icons.flag_outlined),
            label: Text(flagged ? 'Bỏ đánh dấu' : 'Đánh dấu góp ý sai'),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (flagged)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3D6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('Đã đánh dấu: $flagNote'),
            ),
          line('Người học', turn['user_text'] as String, user: true),
          line('AI', turn['ai_reply'] as String),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TagChip('Ngữ pháp: ${errors.length} lỗi'),
              TagChip('Ngữ cảnh: ${Labels.relevance[relevance] ?? relevance}'),
              TagChip(
                'Trôi chảy: ${fluency['words_per_minute']} từ/phút, '
                '${fluency['long_pauses']} lần ngừng dài',
              ),
              for (final e in errors)
                TagChip(
                  '${e['span']} → ${e['correction']} (${Labels.errorType(e['type'] as String)})',
                  filled: true,
                ),
            ],
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Kết quả phân tích thô (JSON)', style: t.labelMedium),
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
                    const JsonEncoder.withIndent('  ').convert(a),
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
        ],
      ),
    );
  }
}
