import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/labels.dart';
import '../models/scenario.dart';
import '../screens/common_widgets.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

/// ADM-03 Quản lý tình huống (UR-20): danh sách, thêm, sửa, ẩn, xóa.
class ScenariosPage extends StatefulWidget {
  final AdminStore store;
  const ScenariosPage({super.key, required this.store});

  @override
  State<ScenariosPage> createState() => _ScenariosPageState();
}

class _ScenariosPageState extends State<ScenariosPage> {
  String _query = '';

  Future<void> _edit([Scenario? s]) async {
    final result = await showDialog<Scenario>(
      context: context,
      builder: (_) => ScenarioEditorDialog(initial: s),
    );
    if (result == null) return;
    widget.store.saveScenario(result);
    if (mounted) {
      showToast(context, s == null ? 'Đã thêm tình huống' : 'Đã lưu thay đổi');
    }
  }

  Future<void> _delete(Scenario s) async {
    final ok = await confirmAction(
      context,
      title: 'Xóa tình huống?',
      message:
          'Xóa "${s.titleVi}" khỏi kho. Phiên luyện cũ vẫn giữ nhưng người học '
          'không chọn được tình huống này nữa. Muốn tạm ngưng thì dùng "Ẩn".',
      confirmLabel: 'Xóa',
      danger: true,
    );
    if (ok) widget.store.deleteScenario(s.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final all = store.scenarios;
    if (all == null) return const Center(child: CircularProgressIndicator());
    final q = _query.toLowerCase();
    final list = all
        .where(
          (s) =>
              q.isEmpty ||
              s.titleVi.toLowerCase().contains(q) ||
              s.titleEn.toLowerCase().contains(q),
        )
        .toList();

    return AdminPage(
      children: [
        AdminPageHeader(
          'Tình huống',
          subtitle:
              '${all.length} tình huống, ${store.hiddenScenarios.length} đang ẩn',
          actions: [
            FilledButton.icon(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text('Thêm tình huống'),
            ),
          ],
        ),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 360,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Tìm theo tên tình huống',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyState(
                  title: 'Không có tình huống phù hợp',
                  message: 'Thử từ khóa khác.',
                )
              else
                AdminTable(
                  columns: const [
                    'Tình huống',
                    'Trình độ',
                    'Mục tiêu',
                    'Vai AI / người học',
                    'Mốc',
                    'Lỗi hay gặp',
                    'Trạng thái',
                    '',
                  ],
                  numericColumns: const {4},
                  rows: [
                    for (final s in list)
                      DataRow(
                        onSelectChanged: (_) => _edit(s),
                        cells: [
                          DataCell(
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.titleVi,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  s.titleEn,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          DataCell(LevelBadge(s.level)),
                          DataCell(Text(Labels.goal(s.goal))),
                          DataCell(Text('${s.aiRole} / ${s.userRole}')),
                          DataCell(Text('${s.milestones.length}')),
                          DataCell(
                            Text(
                              s.commonErrorTypes
                                  .map(Labels.errorType)
                                  .join(', '),
                            ),
                          ),
                          DataCell(
                            store.hiddenScenarios.contains(s.id)
                                ? const StatusBadge.warn(
                                    'Đang ẩn',
                                    icon: Icons.visibility_off_outlined,
                                  )
                                : const StatusBadge(
                                    'Hiển thị',
                                    icon: Icons.check,
                                  ),
                          ),
                          DataCell(
                            PopupMenuButton<String>(
                              tooltip: 'Thao tác',
                              onSelected: (v) => switch (v) {
                                'edit' => _edit(s),
                                'hide' => store.toggleHidden(s.id),
                                _ => _delete(s),
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Sửa'),
                                ),
                                PopupMenuItem(
                                  value: 'hide',
                                  child: Text(
                                    store.hiddenScenarios.contains(s.id)
                                        ? 'Hiện lại'
                                        : 'Ẩn khỏi app',
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    'Xóa',
                                    style: TextStyle(color: AppColors.errorRed),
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

/// ADM-03a Thêm / sửa tình huống: đủ các trường UR-20 yêu cầu.
class ScenarioEditorDialog extends StatefulWidget {
  final Scenario? initial;
  const ScenarioEditorDialog({super.key, this.initial});

  @override
  State<ScenarioEditorDialog> createState() => _ScenarioEditorDialogState();
}

class _ScenarioEditorDialogState extends State<ScenarioEditorDialog> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  late String _level;
  late String _goal;
  late Set<String> _errors;

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    _c = {
      'titleVi': TextEditingController(text: s?.titleVi),
      'titleEn': TextEditingController(text: s?.titleEn),
      'description': TextEditingController(text: s?.descriptionVi),
      'aiRole': TextEditingController(text: s?.aiRole),
      'userRole': TextEditingController(text: s?.userRole),
      'opening': TextEditingController(text: s?.openingLine),
      'vocab': TextEditingController(text: s?.targetVocab.join(', ')),
      'milestones': TextEditingController(
        text: s?.milestones.map((m) => m.descriptionVi).join('\n'),
      ),
    };
    _level = s?.level ?? 'A2';
    _goal = s?.goal ?? 'travel';
    _errors = {...?s?.commonErrorTypes};
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) =>
      (v ?? '').trim().isEmpty ? 'Không được để trống' : null;

  void _save() {
    if (!_form.currentState!.validate()) return;
    final milestones = _c['milestones']!.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    Navigator.pop(
      context,
      Scenario(
        // ponytail: mã sinh từ thời điểm tạo; backend sẽ cấp mã thật.
        id:
            widget.initial?.id ??
            'scn_${DateTime.now().millisecondsSinceEpoch}',
        titleVi: _c['titleVi']!.text.trim(),
        titleEn: _c['titleEn']!.text.trim(),
        level: _level,
        goal: _goal,
        descriptionVi: _c['description']!.text.trim(),
        aiRole: _c['aiRole']!.text.trim(),
        userRole: _c['userRole']!.text.trim(),
        openingLine: _c['opening']!.text.trim(),
        targetVocab: _c['vocab']!.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        milestones: [
          for (var i = 0; i < milestones.length; i++)
            Milestone(id: 'm${i + 1}', descriptionVi: milestones[i]),
        ],
        commonErrorTypes: _errors.toList(),
      ),
    );
  }

  Widget _field(
    String key,
    String label, {
    int lines = 1,
    String? hint,
    bool required = true,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: _c[key],
    minLines: lines,
    maxLines: lines == 1 ? 1 : lines + 2,
    decoration: InputDecoration(labelText: label, helperText: hint),
    validator: validator ?? (required ? _required : null),
  );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 14),
        Expanded(child: b),
      ],
    );
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 820),
        child: Form(
          key: _form,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.initial == null
                            ? 'Thêm tình huống'
                            : 'Sửa tình huống',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      pair(
                        _field('titleVi', 'Tên tiếng Việt'),
                        _field('titleEn', 'Tên tiếng Anh'),
                      ),
                      gap,
                      pair(
                        DropdownButtonFormField<String>(
                          initialValue: _level,
                          decoration: const InputDecoration(
                            labelText: 'Trình độ',
                          ),
                          items: [
                            for (final l in const ['A2', 'B1', 'B2'])
                              DropdownMenuItem(value: l, child: Text(l)),
                          ],
                          onChanged: (v) => setState(() => _level = v!),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: _goal,
                          decoration: const InputDecoration(
                            labelText: 'Mục tiêu',
                          ),
                          items: [
                            for (final g in Labels.goals.entries)
                              DropdownMenuItem(
                                value: g.key,
                                child: Text(g.value),
                              ),
                          ],
                          onChanged: (v) => setState(() => _goal = v!),
                        ),
                      ),
                      gap,
                      _field('description', 'Mô tả cho người học', lines: 3),
                      gap,
                      pair(
                        _field('aiRole', 'Vai AI', hint: 'Ví dụ: Waiter'),
                        _field(
                          'userRole',
                          'Vai người học',
                          hint: 'Ví dụ: Customer',
                        ),
                      ),
                      gap,
                      _field('opening', 'Câu mở đầu của AI (tiếng Anh)'),
                      gap,
                      _field(
                        'milestones',
                        'Các mốc hội thoại',
                        lines: 4,
                        hint: 'Mỗi dòng một mốc, theo thứ tự',
                        validator: (v) =>
                            (v ?? '').trim().split('\n').length < 2
                            ? 'Cần ít nhất 2 mốc'
                            : null,
                      ),
                      gap,
                      _field(
                        'vocab',
                        'Từ vựng mục tiêu',
                        hint: 'Cách nhau bằng dấu phẩy',
                      ),
                      gap,
                      Text(
                        'Loại lỗi hay gặp (dùng cho gợi ý tình huống)',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final e in Labels.errorTypes.entries)
                            FilterChip(
                              label: Text(e.value),
                              selected: _errors.contains(e.key),
                              onSelected: (on) => setState(
                                () => on
                                    ? _errors.add(e.key)
                                    : _errors.remove(e.key),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Hủy'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(onPressed: _save, child: const Text('Lưu')),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ADM-08 Quản lý prompt (UR-26): mỗi loại prompt có nhiều phiên bản, chọn
/// bản đang dùng; sửa thì lưu thành phiên bản mới, không ghi đè bản cũ (để
/// thực nghiệm ghi được phiên bản prompt đã chạy).
class PromptsPage extends StatefulWidget {
  final AdminStore store;
  const PromptsPage({super.key, required this.store});

  @override
  State<PromptsPage> createState() => _PromptsPageState();
}

class _PromptsPageState extends State<PromptsPage> {
  static const _kinds = {'roleplay': 'Nhập vai', 'analysis': 'Phân tích'};
  String _kind = 'roleplay';
  late int _selected;
  final _editor = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _select(widget.store.activePrompt[_kind]!);
  }

  @override
  void dispose() {
    _editor.dispose();
    _note.dispose();
    super.dispose();
  }

  void _select(int version) {
    _selected = version;
    _editor.text = widget.store.prompts[_kind]!
        .firstWhere((p) => p.version == version)
        .content;
  }

  void _saveNew() {
    final current = widget.store.prompts[_kind]!
        .firstWhere((p) => p.version == _selected)
        .content;
    if (_editor.text.trim() == current.trim()) {
      showToast(context, 'Nội dung chưa thay đổi');
      return;
    }
    widget.store.addPromptVersion(
      _kind,
      _editor.text,
      _note.text.trim().isEmpty ? 'Không ghi chú' : _note.text.trim(),
    );
    _note.clear();
    setState(() => _select(widget.store.prompts[_kind]!.last.version));
    showToast(context, 'Đã lưu phiên bản mới (chưa dùng cho người học)');
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final versions = store.prompts[_kind]!.reversed.toList();
    final active = store.activePrompt[_kind]!;
    final t = Theme.of(context).textTheme;

    return AdminPage(
      children: [
        AdminPageHeader(
          'Prompt',
          subtitle:
              'Biến trong ngoặc nhọn như {scenario_description} do backend điền',
          actions: [
            SegmentedButton<String>(
              segments: [
                for (final k in _kinds.entries)
                  ButtonSegment(value: k.key, label: Text(k.value)),
              ],
              selected: {_kind},
              onSelectionChanged: (v) => setState(() {
                _kind = v.first;
                _select(store.activePrompt[_kind]!);
              }),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 280,
              child: AdminCard(
                title: 'Phiên bản',
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (final p in versions)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: p.version == _selected
                              ? AppColors.lightMint
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            onTap: () => setState(() => _select(p.version)),
                            title: Row(
                              children: [
                                Text('v${p.version}', style: t.titleMedium),
                                const SizedBox(width: 8),
                                if (p.version == active)
                                  const StatusBadge('Đang dùng'),
                              ],
                            ),
                            subtitle: Text(
                              '${fmtDate(p.createdAt)} · ${p.note}',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: AdminCard(
                title: 'Prompt ${_kinds[_kind]!.toLowerCase()} – v$_selected',
                trailing: _selected == active
                    ? const StatusBadge('Đang dùng', icon: Icons.check)
                    : OutlinedButton(
                        onPressed: () async {
                          final ok = await confirmAction(
                            context,
                            title: 'Dùng v$_selected?',
                            message:
                                'Các lượt luyện kế tiếp sẽ dùng phiên bản này. '
                                'Phiên đang diễn ra giữ phiên bản cũ đến hết phiên.',
                            confirmLabel: 'Dùng phiên bản này',
                          );
                          if (ok) store.activatePrompt(_kind, _selected);
                        },
                        child: const Text('Đặt làm bản đang dùng'),
                      ),
                child: Column(
                  children: [
                    TextField(
                      controller: _editor,
                      minLines: 16,
                      maxLines: 28,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13.5,
                        height: 1.5,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _note,
                            decoration: const InputDecoration(
                              hintText:
                                  'Ghi chú thay đổi (ví dụ: thêm 3 ví dụ few-shot)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: _saveNew,
                          icon: const Icon(Icons.save_outlined),
                          label: const Text('Lưu thành phiên bản mới'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
