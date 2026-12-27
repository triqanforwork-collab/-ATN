import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../features/authentication/animations/mascot_animation.dart';
import '../features/authentication/widgets/mascot_widget.dart';

/// Các widget nhỏ dùng lại ở nhiều màn (tương ứng component `wf/...` trong Figma).

/// Tiêu đề một khối nội dung, ví dụ "Gợi ý hôm nay".
class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// Thẻ lựa chọn có nút tròn bên trái (khảo sát, chọn chế độ).
class OptionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  const OptionCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? AppColors.lightMint : AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? AppColors.primaryGreen : AppColors.border,
            width: selected ? 1.8 : 1.3,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected ? AppColors.primaryGreen : AppColors.border,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chip nhãn: [filled] = nền đậm (đã chọn / đã dùng), không thì chỉ có viền.
class TagChip extends StatelessWidget {
  final String label;
  final bool filled;
  final VoidCallback? onTap;

  const TagChip(this.label, {super.key, this.filled = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: filled ? AppColors.primaryGreen : AppColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: filled ? AppColors.primaryGreen : AppColors.border,
            width: 1.3,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: filled ? AppColors.white : AppColors.darkGreen,
          ),
        ),
      ),
    );
  }
}

/// Thanh ngang có nhãn và con số (lỗi hay gặp, điểm 4 tiêu chí).
class ValueBar extends StatelessWidget {
  final String label;

  /// null là không đo được, hiện dấu gạch chứ không hiện số 0.
  final int? value;
  final int max;
  final Color trackColor;

  const ValueBar({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    this.trackColor = AppColors.lightMint,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: AppColors.darkGreen),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: max == 0 ? 0 : (value ?? 0) / max,
                minHeight: 10,
                backgroundColor: trackColor,
                color: AppColors.primaryGreen,
              ),
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(
              value == null ? '–' : '$value',
              semanticsLabel: value == null ? 'chưa đo được' : null,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.darkGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ảnh linh vật mèo tĩnh (bản động chỉ dùng ở cụm màn xác thực).
class MascotImage extends StatelessWidget {
  final double size;
  const MascotImage({super.key, this.size = 88});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/logo/weesay_mark_512.png',
      width: size,
      height: size,
    );
  }
}

/// Trạng thái rỗng: linh vật + tiêu đề + mô tả (+ nút nếu có).
class EmptyState extends StatelessWidget {
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
      child: Column(
        children: [
          const MascotImage(),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Khung thẻ bo góc viền nhạt dùng cho các khối nội dung.
class CardBox extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;

  const CardBox({
    super.key,
    required this.child,
    this.color = AppColors.white,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// Nút trong hộp thoại: theme mặc định cho nút rộng hết chiều ngang,
/// trong hàng nút của AlertDialog phải bỏ ràng buộc đó.
final dialogButtonStyle = FilledButton.styleFrom(
  minimumSize: const Size(0, 44),
);

// ---------------------------------------------------------------------------
// Bố cục gọn (10/12/2026): khối nhóm lồng nhau, thẻ chính có linh vật, viên
// thông số, tab viên thuốc. Màu theo bảng tham khảo WS (xanh lá – trắng).
// ---------------------------------------------------------------------------

/// Tiêu đề màn ở đầu tab (Hồ sơ, Lộ trình...) với một nút tùy chọn bên phải.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const ScreenHeader(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (subtitle != null) Text(subtitle!, style: t.labelMedium),
                Text(title, style: t.headlineMedium),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Khối nhóm: nhãn nhỏ phía trên, các dòng nằm chung một nền mint bo góc.
class SectionGroup extends StatelessWidget {
  final String? title;
  final Widget? titleTrailing;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  const SectionGroup({
    super.key,
    this.title,
    this.titleTrailing,
    required this.children,
    this.padding = const EdgeInsets.all(6),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title!,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  ?titleTrailing,
                ],
              ),
            ),
          Container(
            width: double.infinity,
            padding: padding,
            decoration: BoxDecoration(
              color: AppColors.lightMint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Một dòng trong [SectionGroup]: ô biểu tượng trắng, tiêu đề, phụ đề,
/// mũi tên khi bấm được. Cao tối thiểu 56 (vùng chạm đủ 44).
class GroupTile extends StatelessWidget {
  final IconData? icon;
  final Color iconColor;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  const GroupTile({
    super.key,
    this.icon,
    this.iconColor = AppColors.primaryGreen,
    this.leading,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final lead =
        leading ??
        (icon == null
            ? null
            : Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ));
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                if (lead != null) ...[lead, const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: t.titleMedium),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(color: subtitleColor),
                        ),
                    ],
                  ),
                ),
                if (trailing != null)
                  trailing!
                else if (onTap != null)
                  const Icon(Icons.chevron_right, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Thẻ chính của màn: nhãn viết hoa, tiêu đề lớn, nội dung, nút; linh vật WS
/// động ló đầu lên mép thẻ như bảng tham khảo (đầu nằm sau thẻ, hai tay bám
/// lên mép thẻ).
///
/// Linh vật vẫy tay một lần (~1,5 giây) khi thẻ hiện ra hoặc khi quay lại tab
/// chứa nó, rồi đứng yên. Không nháy mắt định kỳ. Người dùng bật "giảm chuyển
/// động" trong máy thì linh vật đứng yên luôn.
class HeroCard extends StatefulWidget {
  final String eyebrow;
  final String title;
  final String? body;
  final Widget? extra;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double mascotWidth;

  const HeroCard({
    super.key,
    required this.eyebrow,
    required this.title,
    this.body,
    this.extra,
    this.actionLabel,
    this.onAction,
    this.mascotWidth = 104,
  });

  @override
  State<HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<HeroCard> {
  static const _waveTime = Duration(milliseconds: 1500);

  MascotExpression _expression = MascotExpression.idle;
  Timer? _timer;
  ValueListenable<TickerModeData>? _tickerMode;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // TickerMode bật lại = tab chứa thẻ vừa được chọn (xem MainShell).
    final notifier = TickerMode.getValuesNotifier(context);
    if (notifier != _tickerMode) {
      _tickerMode?.removeListener(_onTickerMode);
      _tickerMode = notifier..addListener(_onTickerMode);
      if (notifier.value.enabled) _wave();
    }
  }

  void _onTickerMode() {
    if (_tickerMode!.value.enabled) _wave();
  }

  void _wave() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _timer?.cancel();
    setState(() => _expression = MascotExpression.greeting);
    _timer = Timer(_waveTime, () {
      if (mounted) setState(() => _expression = MascotExpression.idle);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tickerMode?.removeListener(_onTickerMode);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final w = widget.mascotWidth;
    // Cùng tỉ lệ với cụm màn xác thực: mép thẻ ở 76% chiều cao linh vật.
    final cardTop = w * kMascotAspectRatio * 0.76;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 12,
            child: ExcludeSemantics(
              child: WeeSayMascotHead(
                expression: _expression,
                width: w,
                blink: false,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: cardTop),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.heroMint,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Chừa chỗ bên phải cho hai tay linh vật bám mép thẻ.
                  Padding(
                    padding: EdgeInsets.only(right: w * 0.7),
                    child: Text(
                      widget.eyebrow.toUpperCase(),
                      style: t.labelMedium?.copyWith(
                        color: AppColors.darkGreen,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(widget.title, style: t.titleLarge),
                  if (widget.body != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      widget.body!,
                      style: t.bodySmall?.copyWith(color: AppColors.darkGreen),
                    ),
                  ],
                  ?widget.extra,
                  if (widget.actionLabel != null) ...[
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: widget.onAction,
                      child: Text(widget.actionLabel!),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 12,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: WeeSayMascotForeground(
                  expression: _expression,
                  width: w,
                  cardTopOffset: cardTop,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Viên thông số nhỏ: "A2", "15 phút/ngày", "🔥 3". Bấm được nếu có [onTap].
class StatPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color iconColor;
  final Color color;
  final VoidCallback? onTap;
  final String? tooltip;

  const StatPill(
    this.label, {
    super.key,
    this.icon,
    this.iconColor = AppColors.primaryGreen,
    this.color = AppColors.lightMint,
    this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final pill = Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: iconColor),
                  const SizedBox(width: 6),
                ],
                // Nhãn dài hoặc cỡ chữ to thì xuống dòng, không tràn.
                Flexible(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.darkGreen,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? pill : Tooltip(message: tooltip!, child: pill);
  }
}

/// Thanh tab dạng viên thuốc: nền mint, tab đang chọn là viên trắng.
/// Dùng trong [DefaultTabController] như TabBar thường.
class PillTabs extends StatelessWidget implements PreferredSizeWidget {
  final List<String> tabs;
  const PillTabs(this.tabs, {super.key});

  @override
  Size get preferredSize => const Size.fromHeight(52);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.lightMint,
        borderRadius: BorderRadius.circular(26),
      ),
      child: TabBar(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: AppColors.cardShadow,
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        labelColor: AppColors.darkGreen,
        unselectedLabelColor: AppColors.textMuted,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        unselectedLabelStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        splashBorderRadius: BorderRadius.circular(22),
        tabs: [for (final t in tabs) Tab(text: t)],
      ),
    );
  }
}

/// Viên thuốc: ô minh họa màu pastel theo trình độ, tiêu đề, phụ đề, thanh
/// tiến độ mảnh (tùy chọn), mũi tên. Dùng cho trình độ ở tab Củng cố và cho
/// tình huống ở tab Luyện nói.
class LevelPill extends StatelessWidget {
  final String level;
  final IconData? icon;
  final String title;
  final String subtitle;
  final bool highlight;
  final int? done;
  final int? total;
  final VoidCallback onTap;

  const LevelPill({
    super.key,
    required this.level,
    this.icon,
    required this.title,
    required this.subtitle,
    this.highlight = false,
    this.done,
    this.total,
    required this.onTap,
  });

  static const order = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

  // Nền pastel nhạt + biểu tượng đậm cùng tông (tương phản biểu tượng ≥ 3:1).
  static const styles = {
    'A1': (Color(0xFFE3F6E8), Color(0xFF1E7E47), Icons.abc),
    'A2': (Color(0xFFEDE7FB), Color(0xFF5B3FA8), Icons.chat_bubble_outline),
    'B1': (Color(0xFFFFF3D6), Color(0xFF8A5A00), Icons.work_outline),
    'B2': (Color(0xFFFFE6DA), Color(0xFFA6431A), Icons.public),
    'C1': (Color(0xFFDDEFFC), Color(0xFF1D5F99), Icons.school_outlined),
    'C2': (Color(0xFFFCE4EC), Color(0xFF9C2A55), Icons.workspace_premium),
  };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (bg, fg, defaultIcon) = styles[level] ?? styles['A1']!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.lightMint,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.white, width: 2),
                  ),
                  child: Icon(icon ?? defaultIcon, color: fg, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: t.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(
                          color: highlight ? AppColors.primaryGreen : null,
                          fontWeight: highlight ? FontWeight.w700 : null,
                        ),
                      ),
                      if (total != null && total! > 0) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: (done ?? 0) / total!,
                                  minHeight: 5,
                                  backgroundColor: AppColors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text('${done ?? 0}/$total', style: t.labelMedium),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
