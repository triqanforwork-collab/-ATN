import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../models/scenario.dart';
import '../models/session.dart';
import 'common_widgets.dart';
import 'feedback_sheet.dart';
import 'summary_screen.dart';

/// Sự cố giả lập để xem các trạng thái lỗi trong prototype.
enum _Issue { none, aiError, offline }

/// Hội thoại ở chế độ luyện tập (PRAC-03) và mô phỏng thực tế (PRAC-05),
/// kèm các trạng thái PRAC-03a…03e. UR-12 · UR-13 · UR-14 · UR-16.
///
/// Prototype chưa ghi âm thật: mỗi lần giữ rồi thả nút micro sẽ lấy lượt
/// tiếp theo trong mock_session.json. Trả về `true` khi về trang chủ.
class ConversationScreen extends StatefulWidget {
  final MockRepository repository;
  final Scenario scenario;
  final PracticeMode mode;

  const ConversationScreen({
    super.key,
    required this.repository,
    required this.scenario,
    required this.mode,
  });

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  List<Turn> _allTurns = [];
  int _shown = 0;
  bool _recording = false;
  bool _processing = false;
  bool _aiErrorPending = false;
  bool _endSuggestionDismissed = false;
  _Issue _issue = _Issue.none;
  final _scroll = ScrollController();

  bool get _practice => widget.mode == PracticeMode.practice;
  List<Turn> get _turns => _allTurns.take(_shown).toList();

  Set<String> get _completed => {
    for (final t in _turns) ...t.analysis.milestonesCompleted,
  };

  int get _completedCount =>
      widget.scenario.milestones.where((m) => _completed.contains(m.id)).length;

  bool get _allDone => _completedCount == widget.scenario.milestones.length;

  @override
  void initState() {
    super.initState();
    widget.repository.getMockSession().then((s) {
      if (mounted) setState(() => _allTurns = s.turns);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // --- Micro ---

  Future<void> _onMicDown() async {
    if (_issue == _Issue.offline || _processing || _aiErrorPending) return;
    if (!widget.repository.micGranted) {
      await _askMicPermission();
      return;
    }
    if (_shown >= _allTurns.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bản prototype đã hết câu mẫu.')),
      );
      return;
    }
    setState(() => _recording = true);
  }

  void _onMicUp() {
    if (!_recording) return;
    setState(() => _recording = false);
    if (_issue == _Issue.aiError) {
      // PRAC-03a: mọi mô hình đều lỗi, giữ lại câu nói, không trả kết quả giả.
      setState(() {
        _issue = _Issue.none;
        _aiErrorPending = true;
      });
      _scrollToEnd();
      return;
    }
    _send();
  }

  Future<void> _send() async {
    setState(() {
      _aiErrorPending = false;
      _processing = true;
    });
    _scrollToEnd();
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    setState(() {
      _processing = false;
      _shown++;
    });
    _scrollToEnd();
  }

  /// PRAC-03c: xin quyền micro (prototype: bấm "Cho phép" là coi như đã cấp).
  Future<void> _askMicPermission() async {
    final allow = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.mic, size: 40, color: AppColors.primaryGreen),
        title: const Text('WeeSay cần dùng micro'),
        content: const Text(
          'Bạn luyện nói bằng giọng, nên ứng dụng cần quyền ghi âm. Âm thanh '
          'chỉ được ghi khi bạn giữ nút micro.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            style: dialogButtonStyle,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cho phép'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Để sau'),
          ),
        ],
      ),
    );
    if (allow == true) widget.repository.micGranted = true;
  }

  // --- Kết thúc ---

  Future<void> _onEndPressed() async {
    if (!_allDone) {
      // PRAC-03e: kết thúc khi chưa đạt hết các mốc.
      final total = widget.scenario.milestones.length;
      final end = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Kết thúc hội thoại?'),
          content: Text(
            'Bạn mới hoàn thành $_completedCount/$total mốc. Phiên vẫn được '
            'lưu và có tổng kết cho các câu đã nói.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Nói tiếp'),
            ),
            FilledButton(
              style: dialogButtonStyle,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Kết thúc'),
            ),
          ],
        ),
      );
      if (end != true) return;
    }
    await _openSummary();
  }

  Future<void> _openSummary() async {
    final goHome = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SummaryScreen(
          repository: widget.repository,
          scenario: widget.scenario,
          mode: widget.mode,
          turns: _turns,
          completedMilestones: _completed,
        ),
      ),
    );
    if (!mounted) return;
    if (goHome == true) {
      Navigator.of(context).pop(true);
    } else {
      // "Luyện lại": bắt đầu lại phiên mới cùng tình huống.
      setState(() {
        _shown = 0;
        _endSuggestionDismissed = false;
        _aiErrorPending = false;
      });
    }
  }

  // --- Giao diện ---

  @override
  Widget build(BuildContext context) {
    final s = widget.scenario;
    final total = s.milestones.length;
    final next = s.milestones
        .where((m) => !_completed.contains(m.id))
        .map((m) => m.descriptionVi)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.titleVi, style: Theme.of(context).textTheme.titleMedium),
        actions: [
          TextButton(onPressed: _onEndPressed, child: const Text('Kết thúc')),
          PopupMenuButton<_Issue>(
            tooltip: 'Giả lập sự cố',
            onSelected: (i) => setState(() => _issue = i),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _Issue.aiError,
                child: Text('Giả lập lỗi AI ở câu tiếp theo'),
              ),
              PopupMenuItem(
                value: _Issue.offline,
                child: Text('Giả lập mất mạng'),
              ),
            ],
          ),
        ],
        // Mốc tiếp theo trong một viên mint ngay dưới tiêu đề.
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(70),
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            padding: const EdgeInsets.fromLTRB(12, 8, 14, 10),
            decoration: BoxDecoration(
              color: AppColors.lightMint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.flag_outlined,
                    size: 20,
                    color: AppColors.primaryGreen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        next ?? 'Đã hoàn thành các mốc',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _completedCount / total,
                          minHeight: 5,
                          backgroundColor: AppColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '$_completedCount/$total',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (_issue == _Issue.offline) _offlineBanner(),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              children: [
                if (!_practice)
                  const _ModeNote(
                    'Chế độ mô phỏng thực tế: không hiện góp ý trong lúc nói.',
                  ),
                _Bubble(text: s.openingLine, fromUser: false),
                for (final t in _turns) ...[
                  _Bubble(
                    text: t.userText,
                    fromUser: true,
                    status: _practice ? t.analysis.status : null,
                    onTap: _practice
                        ? () => showFeedbackSheet(context, turn: t, scenario: s)
                        : null,
                  ),
                  _Bubble(text: t.aiReply, fromUser: false),
                ],
                if (_aiErrorPending) ...[
                  _Bubble(text: _allTurns[_shown].userText, fromUser: true),
                  _aiErrorCard(),
                ],
                if (_processing)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Đang xử lý…',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                if (_allDone && !_endSuggestionDismissed) _endSuggestion(),
                if (_practice && _shown > 0)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Chấm cạnh câu: ✓ xanh = ổn, ! vàng = có góp ý. '
                      'Bấm vào câu để xem góp ý.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          _micArea(),
        ],
      ),
    );
  }

  Widget _offlineBanner() {
    return Container(
      color: AppColors.softPink.withValues(alpha: 0.35),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          const Icon(Icons.wifi_off, size: 20, color: AppColors.errorRed),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Không có kết nối mạng. Kiểm tra Wi-Fi hoặc dữ liệu di động.',
              style: TextStyle(fontSize: 13, color: AppColors.darkGreen),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _issue = _Issue.none),
            child: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }

  Widget _aiErrorCard() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.errorRed),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chưa xử lý được câu này',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.errorRed,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Dịch vụ AI đang gặp sự cố nên WeeSay chưa trả lời và chưa chấm '
            'câu của bạn. Câu nói đã được giữ lại.',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _send,
                  child: const Text('Gửi lại'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _aiErrorPending = false),
                  child: const Text('Nói câu khác'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _endSuggestion() {
    final total = widget.scenario.milestones.length;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.heroMint,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Text(
            'Bạn đã hoàn thành cả $total mốc!',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          const Text(
            'Kết thúc để xem tổng kết, hoặc nói tiếp nếu muốn luyện thêm.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.darkGreen),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _openSummary,
            child: const Text('Xem tổng kết'),
          ),
          TextButton(
            onPressed: () => setState(() => _endSuggestionDismissed = true),
            child: const Text('Nói tiếp'),
          ),
        ],
      ),
    );
  }

  Widget _micArea() {
    final offline = _issue == _Issue.offline;
    final busy = _processing || _aiErrorPending;
    final color = offline || busy
        ? AppColors.border
        : (_recording ? AppColors.errorRed : AppColors.primaryGreen);
    final label = offline
        ? 'Chưa nói được khi mất mạng'
        : (_recording ? 'Đang nghe… thả ra để gửi' : 'Giữ để nói');

    // Khu micro là một khối trắng nổi, cùng kiểu thanh điều hướng.
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.only(top: 12, bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: AppColors.cardShadow,
              blurRadius: 16,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Nhấn giữ = ghi âm, thả ra = gửi (đúng thao tác của bản thật).
            // Semantics: GestureDetector trần không có nhãn, trình đọc màn hình
            // không nhận ra đây là nút (WCAG 4.1.2). Nhấp đúp trong TalkBack /
            // VoiceOver gửi onTap: ghi âm rồi gửi ngay như một lần giữ-thả.
            Semantics(
              button: true,
              enabled: !offline && !busy,
              label: offline ? 'Micro, đang mất mạng' : 'Micro',
              hint: _recording ? 'Đang nghe' : 'Giữ để nói',
              onTap: offline || busy
                  ? null
                  : () {
                      _onMicDown();
                      _onMicUp();
                    },
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('mic'),
                onTapDown: (_) => _onMicDown(),
                onTapUp: (_) => _onMicUp(),
                onTapCancel: _onMicUp,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: _recording ? 84 : 72,
                  height: _recording ? 84 : 72,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    offline ? Icons.mic_off : Icons.mic,
                    color: AppColors.white,
                    size: 34,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeNote extends StatelessWidget {
  final String text;
  const _ModeNote(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.lightMint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.visibility_off_outlined,
            size: 18,
            color: AppColors.primaryGreen,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, color: AppColors.darkGreen),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bong bóng hội thoại. [status] `green`/`yellow` vẽ chấm màu (chế độ luyện tập).
class _Bubble extends StatelessWidget {
  final String text;
  final bool fromUser;
  final String? status;
  final VoidCallback? onTap;

  const _Bubble({
    required this.text,
    required this.fromUser,
    this.status,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bubble = Flexible(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: fromUser ? AppColors.primaryGreen : AppColors.lightMint,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(fromUser ? 16 : 4),
              bottomRight: Radius.circular(fromUser ? 4 : 16),
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 15,
              color: fromUser ? AppColors.white : AppColors.darkGreen,
            ),
          ),
        ),
      ),
    );

    final ok = status == 'green';
    // Trình đọc màn hình đọc cả dòng như một nút: ai nói, trạng thái, nội dung.
    final speaker = fromUser ? 'Câu của bạn' : 'Lời đáp';
    final statusText = status == null ? '' : (ok ? ', ổn' : ', có góp ý');

    return Semantics(
      container: true,
      button: onTap != null,
      label: '$speaker$statusText',
      hint: onTap != null ? 'Chạm để xem góp ý' : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: fromUser
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (fromUser) const SizedBox(width: 40),
            if (status != null)
              // Chấm phân biệt bằng cả màu lẫn biểu tượng (✓ / !), không chỉ
              // màu (WCAG 1.4.1). Vùng chạm 36×36 dù chấm chỉ 22.
              ExcludeSemantics(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Center(
                      child: Container(
                        key: ValueKey('dot-$status'),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: ok
                              ? AppColors.primaryGreen
                              : AppColors.feedbackAmber,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          ok ? Icons.check : Icons.priority_high,
                          size: 15,
                          color: AppColors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            bubble,
            if (!fromUser) const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}
