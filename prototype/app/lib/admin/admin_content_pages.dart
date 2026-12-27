import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/api_client.dart';
import '../models/labels.dart';
import '../models/scenario.dart';
import '../screens/common_widgets.dart';
import 'admin_api.dart';
import 'admin_widgets.dart';

/// ADM-03 Quản lý tình huống (UR-20): danh sách, thêm, sửa, ẩn, xóa.
class ScenariosPage extends StatefulWidget {
  final AdminApi api;
  const ScenariosPage({super.key, required this.api});

  @override
  State<ScenariosPage> createState() => _ScenariosPageState();
}

class _ScenariosPageState extends State<ScenariosPage> {
  String _query = '';

  Future<void> _edit(VoidCallback reload, [Scenario? s]) async {
    final saved = await showDialog<bool>(
      context: context,
      // Lỡ bấm ra ngoài thì không mất những gì đã nhập.
      barrierDismissible: false,
      builder: (_) =>
          ScenarioEditorDialog(initial: s, onSave: widget.api.saveScenario),
    );
    if (saved != true || !mounted) return;
    showToast(context, s == null ? 'Đã thêm tình huống' : 'Đã lưu thay đổi');
    reload();
  }

  Future<void> _setStatus(
    VoidCallback reload,
    Scenario s,
    String status,
    String done,
  ) async {
    final ok = await runAction(
      context,
      () => widget.api.setScenarioStatus(s.id, status),
      done,
    );
    if (ok) reload();
  }

  Future<void> _delete(VoidCallback reload, Scenario s, int sessions) async {
    final ok = await confirmAction(
      context,
      title: 'Xóa tình huống?',
      message:
          'Người học không chọn được "${s.titleVi}" nữa và bạn không khôi '
          'phục được. '
          '${sessions == 0 ? '' : '${fmtInt(sessions)} phiên luyện cũ vẫn giữ. '}'
          'Muốn tạm ngưng thì dùng "Ẩn khỏi ứng dụng".',
      confirmLabel: 'Xóa',
      danger: true,
    );
    if (ok) await _setStatus(reload, s, 'deleted', 'Đã xóa tình huống');
  }

  @override
  Widget build(BuildContext context) =>
      AdminLoader(load: widget.api.scenarios, builder: _page);

  Widget _page(
    BuildContext context,
    List<AdminScenario> all,
    VoidCallback reload,
  ) {
    final q = _query.trim().toLowerCase();
    final list = all
        .where(
          (s) =>
              s.content.titleVi.toLowerCase().contains(q) ||
              s.content.titleEn.toLowerCase().contains(q),
        )
        .toList();

    return AdminPage(
      children: [
        AdminPageHeader(
          'Tình huống',
          subtitle:
              '${all.length} tình huống, ${all.where((s) => s.hidden).length} đang ẩn',
          actions: [
            FilledButton.icon(
              onPressed: () => _edit(reload),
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
                    for (final (content: s, :hidden, :sessions) in list)
                      DataRow(
                        onSelectChanged: (_) => _edit(reload, s),
                        cells: [
                          DataCell(
                            TwoLineCell(s.titleVi, s.titleEn, width: 190),
                          ),
                          DataCell(LevelBadge(s.level)),
                          DataCell(CellText(Labels.goal(s.goal), width: 95)),
                          DataCell(
                            CellText('${s.aiRole} / ${s.userRole}', width: 130),
                          ),
                          DataCell(Text('${s.milestones.length}')),
                          DataCell(
                            CellText(
                              s.commonErrorTypes
                                  .map(Labels.errorType)
                                  .join(', '),
                              width: 145,
                            ),
                          ),
                          DataCell(
                            hidden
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
                                'edit' => _edit(reload, s),
                                'hide' => _setStatus(
                                  reload,
                                  s,
                                  hidden ? 'visible' : 'hidden',
                                  hidden
                                      ? 'Người học lại thấy tình huống này'
                                      : 'Đã ẩn khỏi ứng dụng',
                                ),
                                _ => _delete(reload, s, sessions),
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Sửa'),
                                ),
                                PopupMenuItem(
                                  value: 'hide',
                                  child: Text(
                                    hidden ? 'Hiện lại' : 'Ẩn khỏi ứng dụng',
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

  /// Lưu lên máy chủ. Báo lỗi thì hộp thoại giữ nguyên để sửa rồi lưu lại.
  final Future<void> Function(Scenario) onSave;

  const ScenarioEditorDialog({super.key, this.initial, required this.onSave});

  @override
  State<ScenarioEditorDialog> createState() => _ScenarioEditorDialogState();
}

class _ScenarioEditorDialogState extends State<ScenarioEditorDialog> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  late String _level;
  late String _goal;
  late Set<String> _errors;
  bool _busy = false;
  String? _failure;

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
      'facts': TextEditingController(text: s?.aiFacts),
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

  /// Các mục đã nhập, bỏ mục trống.
  List<String> _split(String key, String separator) => [
    for (final e in _c[key]!.text.split(separator))
      if (e.trim().isNotEmpty) e.trim(),
  ];

  /// Cùng giới hạn với máy chủ (ScenarioContent ở backend/app/admin.py).
  String? _check(String? v, {required int max}) {
    final length = (v ?? '').trim().length;
    if (length == 0) return 'Không được để trống';
    return length > max ? 'Tối đa $max ký tự' : null;
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final milestones = _split('milestones', '\n');
    final scenario = Scenario(
      id: widget.initial?.id ?? '',
      titleVi: _c['titleVi']!.text.trim(),
      titleEn: _c['titleEn']!.text.trim(),
      level: _level,
      goal: _goal,
      descriptionVi: _c['description']!.text.trim(),
      aiRole: _c['aiRole']!.text.trim(),
      userRole: _c['userRole']!.text.trim(),
      openingLine: _c['opening']!.text.trim(),
      targetVocab: _split('vocab', ','),
      milestones: [
        for (final m in milestones) Milestone(id: '', descriptionVi: m),
      ],
      commonErrorTypes: _errors.toList(),
      aiFacts: _c['facts']!.text.trim(),
    );
    try {
      await widget.onSave(scenario);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failure = e.message;
      });
    }
  }

  Widget _field(
    String key,
    String label, {
    int lines = 1,
    String? hint,
    int max = 2000,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: _c[key],
    minLines: lines,
    maxLines: lines == 1 ? 1 : lines + 2,
    decoration: InputDecoration(labelText: label, helperText: hint),
    validator: validator ?? (v) => _check(v, max: max),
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
                        _field('titleVi', 'Tên tiếng Việt', max: 100),
                        _field('titleEn', 'Tên tiếng Anh', max: 100),
                      ),
                      gap,
                      pair(
                        DropdownButtonFormField<String>(
                          isExpanded: true,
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
                          isExpanded: true,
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
                        validator: (_) =>
                            switch (_split('milestones', '\n').length) {
                              < 2 => 'Cần ít nhất 2 mốc',
                              > 10 => 'Tối đa 10 mốc',
                              _ => null,
                            },
                      ),
                      gap,
                      _field(
                        'vocab',
                        'Từ vựng mục tiêu',
                        hint: 'Cách nhau bằng dấu phẩy',
                        validator: (_) => switch (_split('vocab', ',').length) {
                          0 => 'Không được để trống',
                          > 30 => 'Tối đa 30 từ',
                          _ => null,
                        },
                      ),
                      gap,
                      _field(
                        'facts',
                        'Thông tin AI được dùng',
                        lines: 3,
                        hint:
                            'AI chỉ được nói những điều ghi ở đây, ví dụ giá '
                            'tiền, giờ mở cửa',
                        validator: (v) => (v ?? '').trim().length > 2000
                            ? 'Tối đa 2000 ký tự'
                            : null,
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
                  children: [
                    Expanded(
                      child: Text(
                        _failure ?? '',
                        style: const TextStyle(color: AppColors.errorRed),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Hủy'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(_busy ? 'Đang lưu…' : 'Lưu'),
                    ),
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

/// ADM-08 Prompt theo phiên bản (UR-26). Phiên bản đã lưu không sửa được, vì
/// phiên luyện cũ đang trỏ tới; sửa là lưu thành phiên bản mới.
class PromptsPage extends StatefulWidget {
  final AdminApi api;
  const PromptsPage({super.key, required this.api});

  @override
  State<PromptsPage> createState() => _PromptsPageState();
}

class _PromptsPageState extends State<PromptsPage> {
  static const _kinds = {'roleplay': 'Nhập vai', 'analysis': 'Phân tích'};

  /// Phiên bản đang mở trong ô sửa; trống khi chưa tải xong lần đầu.
  PromptVersion? _open;
  final _editor = TextEditingController();
  final _note = TextEditingController();
  String? _problem;
  bool _busy = false;

  @override
  void dispose() {
    _editor.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<List<PromptVersion>> _load() async {
    final all = await widget.api.prompts();
    if (mounted && _open == null) _show(_active(all, 'roleplay'));
    return all;
  }

  static PromptVersion _active(List<PromptVersion> all, String kind) =>
      all.firstWhere((p) => p.kind == kind && p.active);

  void _show(PromptVersion p) {
    _open = p;
    _editor.text = p.content;
    _problem = null;
  }

  Future<void> _switchTo(PromptVersion p) async {
    final edited = _editor.text.trim() != _open!.content.trim();
    if (edited &&
        !await confirmAction(
          context,
          title: 'Bỏ phần đang sửa?',
          message: 'Nội dung bạn vừa sửa chưa được lưu và sẽ mất.',
          confirmLabel: 'Bỏ phần đang sửa',
          danger: true,
        )) {
      return;
    }
    if (mounted) setState(() => _show(p));
  }

  Future<void> _save(VoidCallback reload) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final saved = await widget.api.addPrompt(
        _open!.kind,
        _editor.text,
        _note.text.trim(),
      );
      if (!mounted) return;
      _show(saved);
      _note.clear();
      showToast(context, 'Đã lưu phiên bản ${saved.version}, chưa dùng ngay');
      reload();
    } on ApiException catch (e) {
      // Hiện ngay dưới ô sửa để vừa đọc vừa chữa, không để thông báo trôi mất.
      if (mounted) setState(() => _problem = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _activate(VoidCallback reload) async {
    final p = _open!;
    final ok = await confirmAction(
      context,
      title: 'Dùng phiên bản ${p.version}?',
      message:
          'Các phiên luyện bắt đầu từ bây giờ sẽ dùng phiên bản này. '
          'Phiên đang diễn ra giữ phiên bản cũ đến hết phiên.',
      confirmLabel: 'Dùng phiên bản này',
    );
    if (!ok || !mounted) return;
    await runAction(
      context,
      () => widget.api.activatePrompt(p.id),
      'Đã chuyển sang phiên bản ${p.version}',
    );
    reload();
  }

  @override
  Widget build(BuildContext context) => AdminLoader(
    load: _load,
    builder: (context, all, reload) => AdminPage(
      children: [
        AdminPageHeader(
          'Prompt',
          subtitle: 'Mỗi lần sửa là một phiên bản mới, quay lại bản cũ được',
          actions: [
            SegmentedButton<String>(
              segments: [
                for (final k in _kinds.entries)
                  ButtonSegment(value: k.key, label: Text(k.value)),
              ],
              selected: {_open!.kind},
              onSelectionChanged: (v) => _switchTo(_active(all, v.first)),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 280, child: _versions(all)),
            const SizedBox(width: 16),
            Expanded(child: _editorCard(all, reload)),
          ],
        ),
      ],
    ),
  );

  Widget _versions(List<PromptVersion> all) => AdminCard(
    title: 'Phiên bản',
    padding: const EdgeInsets.all(14),
    child: Column(
      children: [
        for (final p in all.where((p) => p.kind == _open!.kind))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: p.id == _open!.id
                  ? AppColors.lightMint
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onTap: () => _switchTo(p),
                title: Row(
                  children: [
                    Text(
                      'v${p.version}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(width: 8),
                    if (p.active) const StatusBadge('Đang dùng'),
                  ],
                ),
                subtitle: Text(
                  '${fmtDate(p.at)} · '
                  '${p.note.isEmpty ? 'Không ghi chú' : p.note}',
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _editorCard(List<PromptVersion> all, VoidCallback reload) {
    final open = _open!;
    return AdminCard(
      title: 'Prompt ${_kinds[open.kind]!.toLowerCase()} – v${open.version}',
      trailing: _active(all, open.kind).id == open.id
          ? const StatusBadge('Đang dùng', icon: Icons.check)
          : OutlinedButton(
              onPressed: () => _activate(reload),
              child: const Text('Đặt làm bản đang dùng'),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _editor,
            minLines: 16,
            maxLines: 28,
            decoration: InputDecoration(
              errorText: _problem,
              errorMaxLines: 3,
              helperMaxLines: 3,
              helperText: open.kind == 'roleplay'
                  ? 'Máy chủ điền các biến trong ngoặc nhọn như {level}. '
                        'Giữ đủ các biến đang có, không thêm biến mới.'
                  : 'Ba ví dụ mẫu của prompt phân tích nằm trong mã máy chủ, '
                        'phiên bản nào cũng dùng chung.',
            ),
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
                  maxLength: 200,
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: 'Ghi chú thay đổi (ví dụ: thêm luật hỏi lại)',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _busy ? null : () => _save(reload),
                icon: const Icon(Icons.save_outlined),
                label: const Text('Lưu thành phiên bản mới'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
