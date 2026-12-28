import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/api.dart';
import '../data/mock_repository.dart';
import '../data/recorder.dart';
import '../data/tts.dart';
import '../models/scenario.dart';
import '../models/session.dart';
import 'common_widgets.dart';
import 'feedback_sheet.dart';
import 'summary_screen.dart';

/// Hội thoại ở chế độ luyện tập (PRAC-03) và mô phỏng thực tế (PRAC-05),
/// kèm các trạng thái PRAC-03a…03f. UR-12 · UR-13 · UR-14 · UR-16.
///
/// Một câu nói đi qua các bước: giữ nút ([_press]) → ghi âm → thả nút
/// ([_release]) → gửi ([_submit]) → hiện câu đã nhận dạng, đọc lời đáp → hỏi góp
/// ý mỗi giây tới khi AI chấm xong ([_awaitFeedback]).
///
/// Kết thúc thì mở tổng kết ([SummaryScreen]) và trả về lựa chọn ở đó: `true` =
/// về trang chủ, `false` = luyện lại. Chưa nói câu nào thì trả về null.
class ConversationScreen extends StatefulWidget {
  final MockRepository repository;
  final Scenario scenario;
  final PracticeMode mode;

  /// Bài kiểm tra truyền bản giả vì không có micro.
  final Recorder? recorder;

  const ConversationScreen({
    super.key,
    required this.repository,
    required this.scenario,
    required this.mode,
    this.recorder,
  });

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  /// Máy chủ không nhận câu dài hơn, nên tới hạn thì tự gửi.
  static const _maxLength = Duration(seconds: 60);

  /// Ngắn hơn mức này là chạm nhầm, không gửi.
  static const _minLength = Duration(milliseconds: 500);

  late final Recorder _recorder = widget.recorder ?? Recorder();
  final _scroll = ScrollController();

  /// null khi chưa bắt đầu được phiên.
  int? _sessionId;
  ApiException? _startError;

  final List<Turn> _turns = [];

  /// Mã các lượt đang chờ AI chấm.
  final Set<int> _grading = {};

  /// Số thứ tự câu đã ghi âm. Mỗi lần ghi mới là một số mới, chỉ "Gửi lại" mới
  /// dùng lại số cũ: máy chủ nhờ số này để không tính một câu thành hai lượt.
  int _recorded = 0;

  /// Lần giữ nút đang diễn ra; xong với true là micro đã bắt đầu ghi, false là
  /// không ghi được.
  Future<bool>? _pressing;
  bool _recording = false;
  final _length = Stopwatch();
  Timer? _limit;

  /// Đang chờ máy chủ nhận dạng và trả lời.
  bool _sending = false;

  /// Câu chưa xử lý được, kèm cách gửi lại.
  ({ApiException error, Future<Turn> Function() again})? _failed;

  /// Lời nhắc ngắn khi câu vừa rồi không tính là một lượt.
  String? _notice;
  bool _endSuggestionDismissed = false;

  /// Đã sang trang tổng kết; màn này vẫn nằm bên dưới tới khi rời hẳn.
  bool _ended = false;

  bool get _practice => widget.mode == PracticeMode.practice;

  Set<String> get _completed => {
    for (final t in _turns) ...?t.feedback?.milestonesReached,
  };

  int get _completedCount =>
      widget.scenario.milestones.where((m) => _completed.contains(m.id)).length;

  bool get _allDone => _completedCount == widget.scenario.milestones.length;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _limit?.cancel();
    stopSpeaking();
    _recorder.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Tạo phiên trên máy chủ, rồi AI nói câu mở đầu (FR-CONV-02).
  Future<void> _start() async {
    setState(() => _startError = null);
    try {
      final id = await widget.repository.startSession(
        widget.scenario.id,
        widget.mode,
      );
      if (!mounted) return;
      setState(() => _sessionId = id);
      _say(widget.scenario.openingLine);
    } on ApiException catch (e) {
      if (mounted) setState(() => _startError = e);
    }
  }

  void _say(String text) {
    final repo = widget.repository;
    if (repo.soundOn && !_ended) {
      unawaited(speak(context, text, repo.ttsSpeed));
    }
  }

  void _toggleSound() {
    final repo = widget.repository;
    setState(() => repo.soundOn = !repo.soundOn);
    if (!repo.soundOn) unawaited(stopSpeaking());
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

  bool get _micReady => _sessionId != null && !_sending && _failed == null;

  void _press() {
    if (!_micReady || _pressing != null) return;
    setState(() {
      _pressing = _startRecording().then((started) {
        if (!started) _pressing = null; // không có gì để dừng, cho bấm lần khác
        return started;
      });
    });
  }

  Future<bool> _startRecording() async {
    unawaited(stopSpeaking()); // để micro không ghi luôn giọng của AI
    try {
      if (!await _recorder.allowed()) {
        await _askMicPermission();
        return false; // người học đã thả tay để bấm hộp thoại, phải giữ lại nút
      }
      await _recorder.start();
    } on Object catch (e) {
      debugPrint('Ghi âm lỗi: $e');
      if (mounted) {
        setState(() => _notice = 'Máy chưa ghi âm được. Bạn thử lại nhé.');
      }
      return false;
    }
    if (!mounted) return true;
    _length
      ..reset()
      ..start();
    _limit = Timer(_maxLength, _release);
    setState(() {
      _recording = true;
      _notice = null;
    });
    return true;
  }

  /// Thả nút thì gửi. [send] false khi hệ thống ngắt ngang (có cuộc gọi đến,
  /// vuốt về màn hình chính): bỏ câu đang nói dở.
  Future<void> _release({bool send = true}) async {
    // Thả tay rất nhanh thì micro có thể còn đang mở, phải chờ mở xong mới dừng.
    // Vừa tự gửi vì đủ 60 giây thì lần thả tay sau đó không còn gì để làm.
    if (await _pressing != true || _pressing == null) return;
    _pressing = null;
    _limit?.cancel();
    final tooShort = _length.elapsed < _minLength;
    try {
      if (!send || tooShort || !mounted) {
        await _recorder.cancel();
        if (!mounted) return;
        setState(() {
          _recording = false;
          _notice = send
              ? 'Bạn giữ nút trong lúc nói, nói xong mới thả.'
              : null;
        });
        return;
      }
      final audio = await _recorder.stop();
      if (!mounted) return;
      setState(() => _recording = false);
      if (audio == null) {
        setState(() => _notice = 'Mình chưa nghe rõ. Bạn nói lại nhé.');
        return;
      }
      final no = ++_recorded;
      await _submit(() => widget.repository.sendTurn(_sessionId!, no, audio));
    } on Object catch (e) {
      debugPrint('Ghi âm lỗi: $e');
      if (!mounted) return;
      setState(() {
        _recording = false;
        _notice = 'Máy chưa ghi âm được. Bạn thử lại nhé.';
      });
    }
  }

  /// PRAC-03c: nói rõ vì sao cần micro rồi mới mở hộp thoại xin quyền của máy.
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
    if (allow != true) return;
    final granted = await _recorder.allowed(ask: true);
    if (!mounted) return;
    setState(
      () => _notice = granted
          ? 'Giờ bạn giữ nút micro để nói nhé.'
          // Từ chối hai lần thì Android không hiện hộp thoại nữa.
          : 'WeeSay chưa được dùng micro. Bạn bật quyền micro cho WeeSay '
                'trong Cài đặt của máy.',
    );
  }

  // --- Lượt nói ---

  /// Gửi một câu, hoặc gửi lại câu hỏng, rồi hiện câu đã nhận dạng và lời đáp.
  Future<void> _submit(Future<Turn> Function() send) async {
    setState(() {
      _failed = null;
      _notice = null;
      _sending = true;
    });
    _scrollToEnd();
    try {
      final turn = await send();
      if (!mounted) return;
      _keep(turn);
      _say(turn.aiReply!);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 422) {
        // Không nghe thấy lời nói, bản ghi hỏng: mời nói lại, không tính lượt.
        setState(() => _notice = e.message);
      } else {
        // Máy chủ đã lưu câu nói thì chỉ gọi lại phần AI, chưa thì gửi lại bản ghi.
        final saved = e.savedTurn;
        if (saved != null) _keep(saved);
        setState(
          () => _failed = (
            error: e,
            again: saved == null
                ? send
                : () => widget.repository.retryTurn(saved.id),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToEnd();
      }
    }
  }

  /// Đưa lượt vào màn hình. Lượt gửi lại thì đã có sẵn, chỉ thêm lời đáp.
  void _keep(Turn turn) {
    final old = _turns.where((t) => t.id == turn.id).firstOrNull;
    setState(() {
      if (old == null) {
        _turns.add(turn);
      } else {
        old.aiReply = turn.aiReply;
      }
    });
    unawaited(_awaitFeedback(old ?? turn));
  }

  /// Hỏi góp ý mỗi giây tới khi có, tối đa 30 giây. Cả hai chế độ đều cần vì số
  /// mốc đã đạt nằm trong góp ý. Không chấm được thì để trống, không bịa.
  Future<void> _awaitFeedback(Turn turn) async {
    if (turn.feedback != null || !_grading.add(turn.id)) return;
    setState(() {});
    for (var i = 0; i < 30 && mounted && turn.feedback == null; i++) {
      try {
        turn.feedback = await widget.repository.getFeedback(turn.id);
      } on ApiException catch (e) {
        if (e.status != 0) break; // chỉ mất mạng mới đáng hỏi tiếp
      }
      if (turn.feedback == null) {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    if (!mounted) return;
    setState(() => _grading.remove(turn.id));
    if (_allDone) _scrollToEnd(); // cho thấy thẻ gợi ý kết thúc
  }

  /// Chấm lại câu mà AI chưa chấm được; máy chủ chỉ gọi phần còn thiếu.
  Future<void> _regrade(Turn turn) async {
    try {
      await widget.repository.retryTurn(turn.id);
      if (mounted) await _awaitFeedback(turn);
    } on ApiException catch (e) {
      if (mounted) setState(() => _notice = e.message);
    }
  }

  /// Trạng thái chấm hiện cạnh câu (UR-12). Chế độ mô phỏng không hiện gì.
  _Grade? _grade(Turn t) {
    if (!_practice) return null;
    if (t.feedback case final f?) return f.ok ? _Grade.good : _Grade.hints;
    if (_grading.contains(t.id)) return _Grade.pending;
    // Thiếu cả lời đáp thì thẻ báo lỗi đã có nút Gửi lại, gọi lại cả hai phần.
    return t.aiReply == null ? null : _Grade.failed;
  }

  // --- Kết thúc ---

  Future<void> _end() async {
    final repo = widget.repository;
    final nav = Navigator.of(context);
    final id = _sessionId;
    // Chưa nói câu nào thì không có tổng kết, báo máy chủ xóa phiên (FR-CONV-07).
    if (id == null || (_turns.isEmpty && !_sending)) {
      if (id != null) {
        unawaited(repo.endSession(id).then((_) {}, onError: (_) {}));
      }
      return nav.pop();
    }
    if (!_allDone && !await _confirmEnd()) return;
    _ended = true;
    unawaited(stopSpeaking());
    unawaited(_release(send: false)); // TalkBack: micro có thể còn đang ghi
    final home = await nav.push<bool>(
      MaterialPageRoute(
        builder: (_) => SummaryScreen(repository: repo, sessionId: id),
      ),
    );
    if (mounted) nav.pop(home ?? true);
  }

  /// PRAC-03e: kết thúc khi chưa đạt hết các mốc.
  Future<bool> _confirmEnd() async {
    final total = widget.scenario.milestones.length;
    return await showDialog<bool>(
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
        ) ??
        false;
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

    final soundOn = widget.repository.soundOn;
    final screen = Scaffold(
      appBar: AppBar(
        title: Text(s.titleVi, style: Theme.of(context).textTheme.titleMedium),
        actions: [
          IconButton(
            tooltip: soundOn ? 'Tắt giọng đọc' : 'Bật giọng đọc',
            icon: Icon(soundOn ? Icons.volume_up : Icons.volume_off),
            onPressed: _toggleSound,
          ),
          TextButton(onPressed: _end, child: const Text('Kết thúc')),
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
      body: _sessionId == null
          ? Center(
              child: _startError == null
                  ? const CircularProgressIndicator()
                  : EmptyState(
                      title: 'Chưa bắt đầu được phiên luyện',
                      message: _startError!.message,
                      actionLabel: 'Thử lại',
                      onAction: _start,
                    ),
            )
          : Column(
              children: [
                Expanded(child: _messages()),
                _micArea(),
              ],
            ),
    );
    // Nút quay lại của máy cũng là kết thúc, để không bỏ dở phiên đã có câu nói.
    return PopScope<bool>(
      canPop: _sessionId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _end();
      },
      child: screen,
    );
  }

  Widget _messages() {
    final s = widget.scenario;
    return ListView(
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
            grade: _grade(t),
            onTap: switch (_grade(t)) {
              _Grade.good || _Grade.hints => () => showFeedbackSheet(
                context,
                turn: t,
                targetVocab: s.targetVocab,
              ),
              _Grade.failed => () => _regrade(t),
              _ => null,
            },
          ),
          if (t.aiReply case final reply?)
            _Bubble(text: reply, fromUser: false),
        ],
        if (_failed != null) _errorCard(),
        if (_sending) const _Hint('Đang xử lý…'),
        if (_notice case final notice?) _Hint(notice),
        if (_allDone && !_endSuggestionDismissed) _endSuggestion(),
        if (_practice && _turns.any((t) => t.feedback != null))
          const _Hint(
            'Chấm cạnh câu: ✓ xanh = ổn, ! vàng = có góp ý. '
            'Bấm chấm để xem góp ý.',
          ),
      ],
    );
  }

  /// PRAC-03a: AI hỏng hoặc mất mạng, giữ câu nói để gửi lại.
  Widget _errorCard() {
    final (:error, :again) = _failed!;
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
          Text(
            error.message,
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => _submit(again),
                  child: const Text('Gửi lại'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _failed = null),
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
          FilledButton(onPressed: _end, child: const Text('Xem tổng kết')),
          TextButton(
            onPressed: () => setState(() => _endSuggestionDismissed = true),
            child: const Text('Nói tiếp'),
          ),
        ],
      ),
    );
  }

  Widget _micArea() {
    final color = !_micReady
        ? AppColors.border
        : (_recording ? AppColors.errorRed : AppColors.primaryGreen);
    final label = _recording
        ? 'Đang nghe… thả ra để gửi'
        // Lần đầu mở micro có thể mất cả giây, nói ngay thì mất chữ đầu câu.
        : _pressing != null
        ? 'Đang mở micro…'
        : 'Giữ để nói';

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
            // Listener nhận thẳng lúc chạm và lúc nhấc tay: ngón tay xê dịch
            // trong lúc nói vẫn tính là đang giữ, còn GestureDetector thì hủy.
            // Trình đọc màn hình (TalkBack, VoiceOver) không giữ nút được nên
            // chạm hai lần để bắt đầu, chạm hai lần nữa để gửi (WCAG 4.1.2).
            Semantics(
              button: true,
              enabled: _micReady,
              label: 'Micro',
              hint: _recording ? 'Đang nghe, chạm để gửi' : 'Giữ để nói',
              onTap: _micReady
                  ? () => _recording ? _release() : _press()
                  : null,
              excludeSemantics: true,
              child: Listener(
                key: const ValueKey('mic'),
                onPointerDown: (_) => _press(),
                onPointerUp: (_) => _release(),
                onPointerCancel: (_) => _release(send: false),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: _recording ? 84 : 72,
                  height: _recording ? 84 : 72,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.mic, color: AppColors.white, size: 34),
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

/// Dòng chữ nhỏ giữa màn hình: đang xử lý, lời nhắc, chú thích.
class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
      ),
    );
  }
}

/// Chấm cạnh câu nói: đang chấm, ổn (xanh), có góp ý (vàng), chưa chấm được.
/// Mỗi trạng thái có biểu tượng riêng, không chỉ khác màu (WCAG 1.4.1).
enum _Grade {
  pending(AppColors.textMuted, Icons.more_horiz, 'đang chấm', null),
  good(AppColors.primaryGreen, Icons.check, 'ổn', 'Chạm để xem góp ý'),
  hints(
    AppColors.feedbackAmber,
    Icons.priority_high,
    'có góp ý',
    'Chạm để xem góp ý',
  ),
  failed(
    AppColors.textMuted,
    Icons.refresh,
    'chưa chấm được',
    'Chạm để chấm lại',
  );

  final Color color;
  final IconData icon;
  final String label;
  final String? hint;
  const _Grade(this.color, this.icon, this.label, this.hint);
}

/// Bong bóng hội thoại. [grade] khác null thì vẽ chấm cạnh câu.
class _Bubble extends StatelessWidget {
  final String text;
  final bool fromUser;
  final _Grade? grade;
  final VoidCallback? onTap;

  const _Bubble({
    required this.text,
    required this.fromUser,
    this.grade,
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

    // Trình đọc màn hình đọc cả dòng như một nút: ai nói, trạng thái, nội dung.
    final speaker = fromUser ? 'Câu của bạn' : 'Lời đáp';

    return Semantics(
      container: true,
      button: onTap != null,
      label: grade == null ? speaker : '$speaker, ${grade!.label}',
      hint: grade?.hint,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: fromUser
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (fromUser) const SizedBox(width: 40),
            if (grade case final grade?)
              // Vùng chạm 36×36 dù chấm chỉ 22.
              ExcludeSemantics(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Center(
                      child: Container(
                        key: ValueKey('dot-${grade.name}'),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: grade.color,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          grade.icon,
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
