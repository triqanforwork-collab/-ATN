import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/api_client.dart';
import '../screens/common_widgets.dart';
import 'admin_api.dart';

/// Widget dùng chung cho các trang web quản trị. Cùng ngôn ngữ thiết kế với
/// app người học (bảng tham khảo WS): thẻ trắng bo 20, viền xanh nhạt, viên
/// thuốc nền mint; bảng số liệu giữ gọn để đọc nhanh trên màn hình rộng.

/// Màu nền vùng nội dung: trắng ngả mint để thẻ trắng nổi lên.
const adminCanvas = Color(0xFFF4FAF5);

/// Màu thứ hai trong biểu đồ (chế độ mô phỏng); đã kiểm tra với
/// primaryGreen: tách biệt được với người mù màu, tương phản ≥ 3:1 trên nền trắng.
const chartPurple = Color(0xFF7A5FC9);

String fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String fmtDateTime(DateTime d) =>
    '${fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// `1234567` → `1.234.567` (dấu chấm phân cách nghìn theo tiếng Việt).
String fmtInt(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

/// `1.2` → `1,20`.
String fmtDecimal(double v, int digits) =>
    v.toStringAsFixed(digits).replaceAll('.', ',');

/// `0.0929` → `$0,0929`. Chi phí rất nhỏ nên mặc định giữ 4 chữ số.
String fmtUsd(double v, [int digits = 4]) => '\$${fmtDecimal(v, digits)}';

/// Khung cuộn chung cho mọi trang: lề rộng, nội dung tối đa 1280px.
class AdminPage extends StatelessWidget {
  final List<Widget> children;
  const AdminPage({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: MediaQuery.sizeOf(context).width < 1100
          ? const EdgeInsets.fromLTRB(16, 28, 16, 40)
          : const EdgeInsets.fromLTRB(32, 28, 32, 40),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// Tải dữ liệu rồi dựng giao diện: vòng chờ lần đầu, câu lỗi kèm nút Thử lại.
/// Tải lại thì giữ nội dung cũ trên màn tới khi có nội dung mới. [watch] là bộ
/// lọc và số trang đang chọn: đổi thì tải lại.
class AdminLoader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload)
  builder;

  final Object? watch;

  const AdminLoader({
    super.key,
    required this.load,
    required this.builder,
    this.watch,
  });

  @override
  State<AdminLoader<T>> createState() => _AdminLoaderState<T>();
}

class _AdminLoaderState<T> extends State<AdminLoader<T>> {
  late Future<T> _data = widget.load();

  @override
  void didUpdateWidget(AdminLoader<T> old) {
    super.didUpdateWidget(old);
    if (old.watch != widget.watch) _data = widget.load();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _data = widget.load();
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(
          child: EmptyState(
            title: 'Chưa tải được dữ liệu',
            message: errorText(snapshot.error!),
            actionLabel: 'Thử lại',
            onAction: _reload,
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      return widget.builder(context, snapshot.data as T, _reload);
    },
  );
}

/// Câu báo lỗi hiện cho quản trị viên.
String errorText(Object error) => error is ApiException
    ? error.message
    : 'Máy chủ trả về dữ liệu không đọc được. Bạn thử lại sau.';

/// Chạy một thao tác ghi rồi báo [done]; hỏng thì báo lỗi và trả về false.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action,
  String done,
) async {
  try {
    await action();
  } on ApiException catch (e) {
    // Hết phiên thì màn đăng nhập đã nêu lý do.
    if (e.status != 401 && context.mounted) showToast(context, e.message);
    return false;
  }
  if (context.mounted) showToast(context, done);
  return true;
}

/// Đầu trang: tiêu đề, mô tả ngắn, các nút hành động bên phải.
class AdminPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final VoidCallback? onBack;

  const AdminPageHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.actions = const [],
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          if (onBack != null) ...[
            IconButton(
              tooltip: 'Quay lại',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.headlineMedium),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: t.bodyMedium),
                ],
              ],
            ),
          ),
          for (final a in actions) ...[const SizedBox(width: 10), a],
        ],
      ),
    );
  }
}

/// Thẻ trắng chứa một khối nội dung, có tiêu đề tùy chọn.
class AdminCard extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AdminCard({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    title!,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

/// Ô số liệu chính: biểu tượng trong ô mint, nhãn, con số lớn, ghi chú nhỏ.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? note;

  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AdminCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.lightMint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.primaryGreen),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.labelMedium),
                Text(value, style: t.headlineMedium),
                if (note != null) Text(note!, style: t.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lưới tự xuống dòng: mỗi ô rộng tối thiểu [minWidth].
class ResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final double minWidth;
  final double gap;

  const ResponsiveGrid({
    super.key,
    required this.children,
    this.minWidth = 240,
    this.gap = 16,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = (c.maxWidth / minWidth).floor().clamp(1, children.length);
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final ch in children) SizedBox(width: w, child: ch)],
        );
      },
    );
  }
}

/// Nhãn trạng thái nhỏ dạng viên thuốc: luôn có chữ, không chỉ dựa vào màu.
class StatusBadge extends StatelessWidget {
  final String label;
  final Color fg;
  final Color bg;
  final IconData? icon;

  const StatusBadge(
    this.label, {
    super.key,
    this.fg = AppColors.primaryGreen,
    this.bg = AppColors.lightMint,
    this.icon,
  });

  const StatusBadge.warn(String label, {Key? key, IconData? icon})
    : this(
        label,
        key: key,
        fg: const Color(0xFF8A5A00),
        bg: const Color(0xFFFFF3D6),
        icon: icon,
      );

  const StatusBadge.danger(String label, {Key? key, IconData? icon})
    : this(
        label,
        key: key,
        fg: AppColors.errorRed,
        bg: const Color(0xFFFDECEC),
        icon: icon,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Viên trình độ màu pastel lấy cùng bảng màu với [LevelPill] của app.
class LevelBadge extends StatelessWidget {
  final String level;
  const LevelBadge(this.level, {super.key});

  @override
  Widget build(BuildContext context) {
    final (bg, fg, _) = LevelPill.styles[level] ?? LevelPill.styles['A1']!;
    return StatusBadge(level, fg: fg, bg: bg);
  }
}

/// Ô tìm kiếm: ngừng gõ 300 ms mới báo, để không gọi máy chủ theo từng phím.
class SearchBox extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onSearch;
  const SearchBox({super.key, required this.hint, required this.onSearch});

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    decoration: InputDecoration(
      hintText: widget.hint,
      prefixIcon: const Icon(Icons.search),
    ),
    onChanged: (text) {
      _timer?.cancel();
      _timer = Timer(
        const Duration(milliseconds: 300),
        () => widget.onSearch(text.trim()),
      );
    },
  );
}

/// Chân danh sách chia trang: đang xem dòng nào, nút trang trước và trang sau.
class PagerBar extends StatelessWidget {
  final int total;
  final int page;
  final ValueChanged<int> onPage;

  const PagerBar({
    super.key,
    required this.total,
    required this.page,
    required this.onPage,
  });

  @override
  Widget build(BuildContext context) {
    final from = (page - 1) * pageSize + 1;
    final to = min(page * pageSize, total);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          '${fmtInt(from)}–${fmtInt(to)} trong ${fmtInt(total)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Trang trước',
          onPressed: page > 1 ? () => onPage(page - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          tooltip: 'Trang sau',
          onPressed: to < total ? () => onPage(page + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

/// Chữ trong ô bảng, dài quá [width] thì xuống dòng thứ hai rồi cắt bớt.
class CellText extends StatelessWidget {
  final String text;
  final double width;
  const CellText(this.text, {super.key, this.width = 160});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: width),
    child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
  );
}

/// Hai dòng trong ô bảng: dòng chính đậm, dòng phụ nhỏ hơn.
class TwoLineCell extends StatelessWidget {
  final String main;
  final String sub;
  final double width;
  const TwoLineCell(this.main, this.sub, {super.key, this.width = 210});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: width),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          main,
          style: const TextStyle(fontWeight: FontWeight.w700),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          sub,
          style: Theme.of(context).textTheme.bodySmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}

/// Bảng dữ liệu trong thẻ: tiêu đề cột nhỏ, dòng cao vừa. Cửa sổ hẹp thì cuộn
/// ngang, thanh cuộn luôn hiện vì chuột không kéo ngang được.
class AdminTable extends StatefulWidget {
  final List<String> columns;
  final List<DataRow> rows;
  final Set<int> numericColumns;

  const AdminTable({
    super.key,
    required this.columns,
    required this.rows,
    this.numericColumns = const {},
  });

  @override
  State<AdminTable> createState() => _AdminTableState();
}

class _AdminTableState extends State<AdminTable> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AdminTable(:columns, :rows, :numericColumns) = widget;
    return LayoutBuilder(
      builder: (context, c) => Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: DataTable(
              headingRowHeight: 44,
              dataRowMinHeight: 52,
              dataRowMaxHeight: 64,
              horizontalMargin: 12,
              // Cửa sổ 1024: cột sát hơn để nút thao tác không bị khuất.
              columnSpacing: c.maxWidth < 900 ? 10 : 16,
              showCheckboxColumn: false,
              headingTextStyle: Theme.of(context).textTheme.labelMedium,
              dataTextStyle: const TextStyle(
                fontSize: 14,
                color: AppColors.darkGreen,
              ),
              dividerThickness: 0.6,
              columns: [
                for (var i = 0; i < columns.length; i++)
                  DataColumn(
                    label: Text(columns[i]),
                    numeric: numericColumns.contains(i),
                  ),
              ],
              rows: rows,
            ),
          ),
        ),
      ),
    );
  }
}

/// Biểu đồ cột một chuỗi: mỗi cột có chú thích khi rê chuột, nhãn trục dưới
/// thưa (đầu, giữa, cuối), giá trị lớn nhất ghi trực tiếp trên cột.
class MiniBarChart extends StatelessWidget {
  final List<int> values;
  final List<String> labels;
  final String unit;
  final double height;

  const MiniBarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.unit,
    this.height = 180,
  });

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold(1, max); // toàn số 0 thì vẫn chia được
    final small = Theme.of(context).textTheme.bodySmall;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Tooltip(
                    message: '${labels[i]}: ${values[i]} $unit',
                    child: Padding(
                      // Khe 2px giữa các cột.
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (values[i] == maxV)
                            Text('${values[i]}', style: small),
                          Container(
                            height: (height - 22) * values[i] / maxV,
                            decoration: BoxDecoration(
                              color: i == values.length - 1
                                  ? AppColors.primaryGreen
                                  : AppColors.primaryGreen.withValues(
                                      alpha: 0.55,
                                    ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(labels.first, style: small),
            const Spacer(),
            Text(labels[labels.length ~/ 2], style: small),
            const Spacer(),
            Text(labels.last, style: small),
          ],
        ),
      ],
    );
  }
}

/// Thanh 100% hai phần có chú giải và số phần trăm ghi trực tiếp.
class ShareBar extends StatelessWidget {
  final String leftLabel;
  final int left;
  final String rightLabel;
  final int right;

  const ShareBar({
    super.key,
    required this.leftLabel,
    required this.left,
    required this.rightLabel,
    required this.right,
  });

  @override
  Widget build(BuildContext context) {
    Widget legend(Color c, String label, int v) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text('$label · $v%', style: const TextStyle(fontSize: 14)),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              flex: left,
              child: Tooltip(
                message: '$leftLabel: $left%',
                child: Container(
                  height: 18,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryGreen,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(6),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              flex: right,
              child: Tooltip(
                message: '$rightLabel: $right%',
                child: Container(
                  height: 18,
                  decoration: const BoxDecoration(
                    color: chartPurple,
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(6),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 20,
          runSpacing: 6,
          children: [
            legend(AppColors.primaryGreen, leftLabel, left),
            legend(chartPurple, rightLabel, right),
          ],
        ),
      ],
    );
  }
}

/// Hộp thoại xác nhận hành động khó hoàn tác (xóa, khóa).
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: dialogButtonStyle.copyWith(
            backgroundColor: danger
                ? const WidgetStatePropertyAll(AppColors.errorRed)
                : null,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Hỏi trước khi bỏ chữ chưa lưu.
Future<bool> confirmDiscard(BuildContext context) => confirmAction(
  context,
  title: 'Bỏ phần đang sửa?',
  message: 'Nội dung bạn vừa sửa chưa được lưu và sẽ mất.',
  confirmLabel: 'Bỏ phần đang sửa',
  danger: true,
);

/// Đóng hộp thoại sau khi lưu xong. Hộp thoại đã đóng rồi (còn đang mờ dần) thì
/// thôi, vì đóng lần nữa là đóng luôn trang bên dưới.
void closeSaved(BuildContext context) {
  if (context.mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
    Navigator.pop(context, true);
  }
}

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      width: 420,
    ),
  );
}
