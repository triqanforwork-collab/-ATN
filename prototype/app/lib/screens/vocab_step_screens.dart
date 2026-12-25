import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../data/speech.dart';
import '../data/tts.dart';
import '../models/labels.dart';
import '../models/learning.dart';
import 'common_widgets.dart';

/// Ba bước học của một bài từ vựng. Màn của mỗi bước đóng lại bằng
/// `pop(bước muốn làm tiếp)`, hoặc `pop()` để về lộ trình.
enum LessonStep { cards, quiz, dictation }

// Màu dùng chung cho lộ trình và các bước học.
const leafGreen = Color(0xFF36A04F); // biểu tượng trắng trên nền này đạt 3:1
const stepGold = Color(0xFFFFC93C);
const _amberBg = Color(0xFFFFF3D6);
const _amberText = Color(0xFF5F3E00);
const _wrongBg = Color(0xFFFDECEC);
const _wrongText = Color(0xFF9B2C2C);
const _lip = Color(0xFFD5EBD9);

// ---------------------------------------------------------------------------
// Widget chung
// ---------------------------------------------------------------------------

enum CatPose { sit, yay }

/// Mèo WeeSay đủ thân: ngồi hoặc ăn mừng.
class CatImage extends StatelessWidget {
  final CatPose pose;
  final double height;
  const CatImage(this.pose, {super.key, required this.height});

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/mascot/cat_${pose.name}.png', height: height);
}

/// Thanh tiến độ bo tròn.
class StepBar extends StatelessWidget {
  final double value;
  const StepBar(this.value, {super.key});

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value,
    minHeight: 10,
    borderRadius: BorderRadius.circular(6),
    color: leafGreen,
    backgroundColor: const Color(0xFFE3F1E7),
  );
}

/// Nút có mép dày phía dưới. [filled] là nút chính nền xanh.
class LipButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool filled;

  const LipButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.filled = true,
  });

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    final (face, lip, text) = !on
        ? (
            const Color(0xFFE6EEE8),
            const Color(0xFFD3DFD7),
            AppColors.textMuted,
          )
        : filled
        ? (AppColors.primaryGreen, const Color(0xFF14592F), AppColors.white)
        : (AppColors.white, _lip, AppColors.primaryGreen);
    final radius = BorderRadius.circular(20);
    return Semantics(
      button: true,
      enabled: on,
      child: Container(
        padding: const EdgeInsets.only(bottom: 5),
        decoration: BoxDecoration(color: lip, borderRadius: radius),
        child: Material(
          color: face,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: on && !filled
                ? const BorderSide(color: _lip, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Center(
                heightFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: text,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Khung một bước học: nút đóng, thanh tiến độ, nội dung cuộn được, phần đáy.
class _StepScaffold extends StatelessWidget {
  final int done;
  final int position;
  final int total;

  /// Thoát thì mất phần đang làm: hỏi lại trước.
  final bool confirmExit;
  final Widget body;
  final Widget bottom;

  const _StepScaffold({
    required this.done,
    required this.position,
    required this.total,
    this.confirmExit = false,
    required this.body,
    required this.bottom,
  });

  Future<void> _close(BuildContext context) async {
    final navigator = Navigator.of(context);
    if (confirmExit) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Dừng ở đây?'),
          content: const Text(
            'Phần đang làm chưa được lưu, lần sau sẽ bắt đầu lại từ câu đầu.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Thoát'),
            ),
            FilledButton(
              style: dialogButtonStyle,
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Làm tiếp'),
            ),
          ],
        ),
      );
      if (leave != true) return;
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<LessonStep>(
      canPop: !confirmExit,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _close(context);
      },
      child: Scaffold(
        body: SafeArea(
          child: _Narrow(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Đóng',
                        icon: const Icon(Icons.close, size: 28),
                        color: AppColors.textMuted,
                        onPressed: () => _close(context),
                      ),
                      const SizedBox(width: 4),
                      Expanded(child: StepBar(done / total)),
                      const SizedBox(width: 12),
                      Text(
                        '$position/$total',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                Expanded(child: body),
                bottom,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Màn rộng (máy tính bảng, trình duyệt) thì gom nội dung vào giữa.
class _Narrow extends StatelessWidget {
  final Widget child;
  const _Narrow({required this.child});

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: child,
    ),
  );
}

/// Kết quả sau một bước.
class _StepResult extends StatelessWidget {
  final CatPose pose;
  final String title;
  final String message;
  final List<(String value, String label)> stats;
  final (String, LessonStep?) primary;
  final (String, LessonStep?) secondary;

  const _StepResult({
    required this.pose,
    required this.title,
    required this.message,
    this.stats = const [],
    required this.primary,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget button((String, LessonStep?) b, bool filled) => LipButton(
      b.$1,
      filled: filled,
      onPressed: () => Navigator.of(context).pop(b.$2),
    );
    return Scaffold(
      body: SafeArea(
        child: _Narrow(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          ExcludeSemantics(
                            child: CatImage(
                              pose,
                              // Máy thấp thì thu mèo lại để không che điểm.
                              height: min(
                                220,
                                MediaQuery.sizeOf(context).height * .27,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: t.headlineMedium?.copyWith(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            message,
                            textAlign: TextAlign.center,
                            style: t.bodyMedium?.copyWith(fontSize: 16),
                          ),
                          if (stats.isNotEmpty) ...[
                            const SizedBox(height: 24),
                            Row(
                              children: [
                                for (final (i, s) in stats.indexed) ...[
                                  if (i > 0) const SizedBox(width: 14),
                                  Expanded(child: _stat(t, s)),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                button(primary, true),
                const SizedBox(height: 12),
                button(secondary, false),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(TextTheme t, (String, String) s) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
    decoration: BoxDecoration(
      color: AppColors.lightMint,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      children: [
        Text(
          s.$1,
          style: t.headlineMedium?.copyWith(
            fontWeight: FontWeight.w900,
            color: AppColors.primaryGreen,
          ),
        ),
        Text(s.$2, textAlign: TextAlign.center, style: t.labelMedium),
      ],
    ),
  );
}

/// Khung thông báo có biểu tượng (kết quả mic).
class _Notice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final bool good;

  const _Notice(this.icon, this.title, this.body, {this.good = false});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final color = good ? AppColors.primaryGreen : _amberText;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: good ? const Color(0xFFDDF5E3) : _amberBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                  Text(
                    body,
                    style: t.bodySmall?.copyWith(fontSize: 14, color: color),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bước 1: học thẻ
// ---------------------------------------------------------------------------

/// Học thẻ (LEARN-04 mặt trước, LEARN-04a mặt sau). Thoát giữa chừng thì lần
/// sau vào lại đúng thẻ đang dở.
class VocabCardsScreen extends StatefulWidget {
  final MockRepository repository;
  final VocabLesson lesson;

  /// Nghe một lần bằng mic; test thay bằng hàm giả.
  final Future<HearResult> Function() listen;

  const VocabCardsScreen({
    super.key,
    required this.repository,
    required this.lesson,
    this.listen = listenOnce,
  });

  @override
  State<VocabCardsScreen> createState() => _VocabCardsScreenState();
}

class _VocabCardsScreenState extends State<VocabCardsScreen> {
  int? _card;
  bool _flipped = false;
  bool _finished = false;
  bool _listening = false;
  HearResult? _heard;

  /// Tăng khi đổi thẻ hoặc bấm mic lại, để bỏ kết quả của lần nghe cũ.
  int _hearing = 0;

  List<VocabWord> get _words => widget.lesson.words;

  @override
  void initState() {
    super.initState();
    widget.repository.getLearningProgress().then((p) {
      final seen = p[widget.lesson.id] ?? 0;
      if (mounted) setState(() => _card = seen < _words.length ? seen : 0);
    });
  }

  @override
  void dispose() {
    cancelListening();
    stopSpeaking();
    super.dispose();
  }

  void _stopHearing() {
    _hearing++;
    if (_listening) cancelListening();
    _listening = false;
    _heard = null;
  }

  Future<void> _next() async {
    final seen = _card! + 1;
    final last = seen == _words.length;
    setState(() {
      _stopHearing();
      _flipped = false;
      if (last) {
        _finished = true;
      } else {
        _card = seen;
      }
    });
    await widget.repository.saveCardsSeen(widget.lesson.id, seen);
    if (last) await widget.repository.markPracticedToday();
  }

  void _back() => setState(() {
    _stopHearing();
    _flipped = false;
    _card = _card! - 1;
  });

  Future<bool> _askConsent() async {
    if (await widget.repository.getMicConsent()) return true;
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kiểm tra bằng giọng nói'),
        content: const Text(
          'Khi bạn bấm mic, giọng nói được gửi tới dịch vụ nhận giọng nói của '
          'máy (Google hoặc Apple) để xem máy nghe ra từ nào. WeeSay không '
          'lưu ghi âm và không chấm phát âm.\n\n'
          'Không dùng mic thì bạn vẫn học bình thường.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Để sau'),
          ),
          FilledButton(
            style: dialogButtonStyle,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Đồng ý'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    await widget.repository.setMicConsent();
    return true;
  }

  Future<void> _listen() async {
    if (_listening) {
      setState(_stopHearing); // bấm lần nữa là dừng
      return;
    }
    if (!await _askConsent() || !mounted) return;
    setState(() {
      _stopHearing();
      _listening = true;
    });
    final turn = _hearing;
    final result = await widget.listen();
    if (!mounted || turn != _hearing) return;
    setState(() {
      _listening = false;
      _heard = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    if (card == null) return const Scaffold();
    final n = _words.length;
    if (_finished) {
      return _StepResult(
        pose: CatPose.yay,
        title: 'Đã xem hết $n thẻ!',
        message: 'Giờ thử xem bạn nhớ được bao nhiêu từ nhé',
        primary: ('Luyện tập ngay', LessonStep.quiz),
        secondary: ('Về lộ trình', null),
      );
    }
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return _StepScaffold(
      done: card,
      position: card + 1,
      total: n,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: reduceMotion ? 0 : 360),
          // Mặt cũ quay đi ở nửa đầu, mặt mới quay vào ở nửa sau.
          switchInCurve: const Interval(.5, 1, curve: Curves.easeOut),
          switchOutCurve: const Interval(.5, 1, curve: Curves.easeOut),
          transitionBuilder: (child, a) => AnimatedBuilder(
            animation: a,
            child: child,
            builder: (_, child) => Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0008)
                ..rotateY((1 - a.value) * pi / 2),
              child: child,
            ),
          ),
          child: _face(context, _words[card], ValueKey((card, _flipped))),
        ),
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: Row(
          children: [
            Expanded(
              child: LipButton(
                'Trước',
                filled: false,
                onPressed: card == 0 ? null : _back,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: LipButton(
                card == n - 1 ? 'Xong' : 'Tiếp',
                onPressed: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _face(BuildContext context, VocabWord w, Key key) {
    final back = _flipped;
    final edge = back ? const Color(0xFFBFE6CA) : _lip;
    return Container(
      key: key,
      padding: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: edge,
        borderRadius: BorderRadius.circular(34),
      ),
      child: Material(
        color: back ? AppColors.lightMint : AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(34),
          side: BorderSide(color: edge, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          hoverColor: Colors.transparent,
          onTap: () => setState(() => _flipped = !_flipped),
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(width: double.infinity),
                      Column(
                        children: back
                            ? _backSide(context, w)
                            : _frontSide(context, w),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(
                          back
                              ? 'Chạm vào thẻ để xem lại từ'
                              : 'Chạm vào thẻ để xem nghĩa',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _frontSide(BuildContext context, VocabWord w) {
    final t = Theme.of(context).textTheme;
    final again = _heard != null;
    return [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          w.word,
          style: t.headlineMedium?.copyWith(
            fontSize: 44,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text(w.ipa, style: t.bodyMedium?.copyWith(fontSize: 18)),
      const SizedBox(height: 28),
      if (_heard != null) ...[
        _hearNotice(w, _heard!),
        const SizedBox(height: 24),
      ],
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RoundAction(
            icon: Icons.volume_up,
            label: again ? 'Nghe lại' : 'Nghe',
            background: const Color(0xFFDDF5E3),
            foreground: AppColors.primaryGreen,
            // Đang nghe người học nói thì không phát tiếng đè lên.
            onTap: _listening
                ? null
                : () => speak(context, w.word, widget.repository.ttsSpeed),
          ),
          const SizedBox(width: 24),
          _RoundAction(
            icon: _listening ? Icons.stop : Icons.mic,
            label: _listening
                ? 'Đang nghe…'
                : again
                ? 'Nói lại'
                : 'Nói',
            background: _listening
                ? AppColors.feedbackAmber
                : AppColors.primaryGreen,
            foreground: AppColors.white,
            onTap: _listen,
          ),
        ],
      ),
    ];
  }

  Widget _hearNotice(VocabWord w, HearResult r) => switch (r.status) {
    HearStatus.heard when heardMatches(w, r.heard) => _Notice(
      Icons.check_circle,
      'Đúng rồi!',
      'Máy nghe ra “${w.word}”',
      good: true,
    ),
    HearStatus.heard => _Notice(
      Icons.hearing,
      'Máy nghe thành “${r.heard.first}”',
      'Nghe lại rồi thử lần nữa nhé',
    ),
    HearStatus.silent => const _Notice(
      Icons.hearing,
      'Máy chưa nghe rõ',
      'Bấm Nói lại rồi đọc to từ này nhé',
    ),
    HearStatus.denied => const _Notice(
      Icons.mic_off,
      'Chưa có quyền dùng micro',
      'Bật micro cho WeeSay trong cài đặt của máy. Bạn vẫn học tiếp được.',
    ),
    HearStatus.offline => const _Notice(
      Icons.wifi_off,
      'Chưa kiểm tra được vì mất mạng',
      'Có mạng rồi thử lại nhé. Bạn vẫn học tiếp được.',
    ),
    HearStatus.unavailable => const _Notice(
      Icons.mic_off,
      'Máy này chưa nhận được giọng nói',
      'Bạn vẫn học tiếp bình thường nhé.',
    ),
  };

  List<Widget> _backSide(BuildContext context, VocabWord w) {
    final t = Theme.of(context).textTheme;
    return [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          Labels.partsOfSpeech[w.pos] ?? w.pos,
          style: t.labelMedium?.copyWith(color: AppColors.primaryGreen),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        w.meaningVi,
        textAlign: TextAlign.center,
        style: t.headlineMedium?.copyWith(
          fontSize: 34,
          height: 1.2,
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 24),
      Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 6, 14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    _highlight(w),
                    style: t.titleMedium?.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    w.exampleVi,
                    style: t.bodyMedium?.copyWith(fontSize: 16),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Nghe câu ví dụ',
              color: AppColors.primaryGreen,
              icon: const Icon(Icons.volume_up),
              onPressed: () =>
                  speak(context, w.example, widget.repository.ttsSpeed),
            ),
          ],
        ),
      ),
    ];
  }

  /// Câu ví dụ, tô đậm từ đang học (kể cả khi thêm đuôi: "vegetables").
  static TextSpan _highlight(VocabWord w) {
    final m = RegExp(
      '\\b${RegExp.escape(w.word)}\\w*',
      caseSensitive: false,
    ).firstMatch(w.example);
    if (m == null) return TextSpan(text: w.example);
    return TextSpan(
      children: [
        TextSpan(text: w.example.substring(0, m.start)),
        TextSpan(
          text: m[0],
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            color: AppColors.primaryGreen,
          ),
        ),
        TextSpan(text: w.example.substring(m.end)),
      ],
    );
  }
}

/// Nút tròn có nhãn bên dưới (Nghe, Nói).
class _RoundAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;

  const _RoundAction({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 96,
    child: Column(
      children: [
        Opacity(
          opacity: onTap == null ? .5 : 1,
          child: IconButton.filled(
            tooltip: label,
            style: IconButton.styleFrom(
              backgroundColor: background,
              disabledBackgroundColor: background,
              foregroundColor: foreground,
              disabledForegroundColor: foreground,
              fixedSize: const Size.square(72),
              iconSize: 32,
            ),
            onPressed: onTap,
            icon: Icon(icon),
          ),
        ),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: AppColors.darkGreen),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Bước 2: luyện tập
// ---------------------------------------------------------------------------

/// Luyện tập (LEARN-05): chọn 1 trong 4. Đúng từ 80% thì xong bài.
class VocabQuizScreen extends StatefulWidget {
  final MockRepository repository;
  final VocabLesson lesson;

  /// Bài sẽ mở khi qua luyện tập; null nếu là bài cuối của trình độ.
  final VocabLesson? next;
  final Random? random;

  const VocabQuizScreen({
    super.key,
    required this.repository,
    required this.lesson,
    this.next,
    this.random,
  });

  @override
  State<VocabQuizScreen> createState() => _VocabQuizScreenState();
}

class _VocabQuizScreenState extends State<VocabQuizScreen> {
  late final _quiz = buildQuiz(widget.lesson, widget.random ?? Random());
  int _index = 0;
  int _right = 0;
  String? _chosen;

  /// Điểm cao nhất sau khi lưu; khác null là đã làm xong.
  int? _best;

  QuizQuestion get _q => _quiz[_index];

  void _choose(String option) {
    if (_chosen != null) return;
    setState(() {
      _chosen = option;
      if (option == _q.answer) _right++;
    });
  }

  Future<void> _continue() async {
    if (_chosen == null) return;
    if (_index < _quiz.length - 1) {
      setState(() {
        _index++;
        _chosen = null;
      });
      return;
    }
    final repo = widget.repository;
    await repo.saveStepScore(
      widget.lesson.id,
      'quiz',
      _right * 100 ~/ _quiz.length,
    );
    final p = VocabProgress.of(await repo.getLearningProgress(), widget.lesson);
    if (mounted) setState(() => _best = p.quizBest);
  }

  @override
  Widget build(BuildContext context) {
    if (_best != null) return _result(_best!);
    final t = Theme.of(context).textTheme;
    final chosen = _chosen;
    return _StepScaffold(
      done: _index + (chosen == null ? 0 : 1),
      position: _index + 1,
      total: _quiz.length,
      confirmExit: _index > 0 || chosen != null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        children: [
          Text(
            _q.toEnglish ? 'Từ nào có nghĩa là' : 'Từ này nghĩa là gì',
            style: t.bodyMedium?.copyWith(fontSize: 16),
          ),
          Text(
            _q.prompt,
            style: t.headlineMedium?.copyWith(
              fontSize: 32,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          for (final o in _q.options) _option(context, o),
        ],
      ),
      bottom: chosen == null
          ? const SizedBox(height: 16)
          : _Feedback(
              right: chosen == _q.answer,
              answer: _q.answer,
              button: _index == _quiz.length - 1 ? 'Xem kết quả' : 'Câu tiếp',
              onNext: _continue,
            ),
    );
  }

  Widget _option(BuildContext context, String o) {
    final chosen = _chosen;
    final isAnswer = chosen != null && o == _q.answer;
    final isWrong = chosen == o && !isAnswer;
    final (face, edge, text, icon) = isAnswer
        ? (
            const Color(0xFFDDF5E3),
            leafGreen,
            AppColors.darkGreen,
            Icons.check_circle,
          )
        : isWrong
        ? (_wrongBg, const Color(0xFFE59A9A), _wrongText, Icons.cancel)
        : (AppColors.white, _lip, AppColors.darkGreen, null);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        enabled: chosen == null,
        child: Container(
          padding: const EdgeInsets.only(bottom: 4),
          decoration: BoxDecoration(
            color: edge,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Material(
            color: face,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: edge, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: chosen == null ? () => _choose(o) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          o,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontSize: 18,
                                fontWeight: icon == null
                                    ? FontWeight.w700
                                    : FontWeight.w800,
                                color: text,
                              ),
                        ),
                      ),
                      if (icon != null)
                        Icon(
                          icon,
                          color: isAnswer ? AppColors.primaryGreen : _wrongText,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _result(int best) {
    final passedNow = _right * 100 ~/ _quiz.length >= quizPassPercent;
    final next = widget.next;
    final stats = [('$_right/${_quiz.length}', 'câu đúng')];
    if (passedNow) {
      return _StepResult(
        pose: CatPose.yay,
        title: 'Xong bài ${widget.lesson.titleVi}!',
        message: next == null
            ? 'Bạn đã học hết các bài của trình độ này'
            : 'Bài “${next.titleVi}” đã mở',
        stats: [('${widget.lesson.words.length}', 'từ đã học'), ...stats],
        primary: ('Về lộ trình', null),
        secondary: ('Nghe viết bài này', LessonStep.dictation),
      );
    }
    return _StepResult(
      pose: CatPose.sit,
      title: 'Cố thêm chút nữa nhé!',
      message: best >= quizPassPercent
          ? 'Kết quả cao nhất của bạn vẫn là $best%'
          : 'Đúng từ $quizPassPercent% để mở bài sau, làm lại bao nhiêu lần '
                'cũng được',
      stats: stats,
      primary: ('Làm lại', LessonStep.quiz),
      secondary: ('Về lộ trình', null),
    );
  }
}

/// Khối phản hồi ở đáy sau khi trả lời (luyện tập, nghe viết).
class _Feedback extends StatelessWidget {
  final bool right;
  final String answer;
  final String? note;
  final String button;
  final VoidCallback onNext;

  const _Feedback({
    required this.right,
    required this.answer,
    this.note,
    required this.button,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final color = right ? AppColors.primaryGreen : _amberText;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          decoration: BoxDecoration(
            color: right ? AppColors.lightMint : _amberBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: EdgeInsets.only(right: right ? 130 : 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        right ? 'Đúng rồi!' : 'Đáp án: $answer',
                        style: t.titleLarge?.copyWith(color: color),
                      ),
                      if (note != null)
                        Text(
                          note!,
                          style: t.bodyMedium?.copyWith(color: color),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              LipButton(button, onPressed: onNext),
            ],
          ),
        ),
        if (right)
          const Positioned(
            right: 18,
            top: -48,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: CatImage(CatPose.yay, height: 100),
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Bước 3: nghe viết
// ---------------------------------------------------------------------------

/// Nghe viết (LEARN-06): nghe từng từ rồi gõ lại. Không bắt buộc.
class VocabDictationScreen extends StatefulWidget {
  final MockRepository repository;
  final VocabLesson lesson;
  final Random? random;

  const VocabDictationScreen({
    super.key,
    required this.repository,
    required this.lesson,
    this.random,
  });

  @override
  State<VocabDictationScreen> createState() => _VocabDictationScreenState();
}

class _VocabDictationScreenState extends State<VocabDictationScreen> {
  late final _words = [...widget.lesson.words]..shuffle(widget.random);
  final _input = TextEditingController();
  final _focus = FocusNode();
  int _index = 0;
  int _right = 0;
  bool _checked = false;
  bool _finished = false;

  /// Bộ gõ tiếng Việt đang bật (gõ ra chữ có dấu): nhắc người học tắt đi.
  bool _vietnameseIme = false;

  VocabWord get _word => _words[_index];
  bool get _correct => lettersOf(_input.text) == lettersOf(_word.word);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _say());
  }

  @override
  void dispose() {
    stopSpeaking();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _say({bool slow = false}) {
    if (!mounted) return;
    final speed = widget.repository.ttsSpeed;
    speak(context, _word.word, slow ? speed * .6 : speed);
  }

  /// Chỉ nhận chữ cái, dấu cách và dấu nháy đã hiện sẵn trên ô.
  TextEditingValue _onlyLetters(TextEditingValue _, TextEditingValue v) {
    final letters = v.text.replaceAll(RegExp(r'[^a-zA-Z]'), '');
    // Chỉ xét chữ có dấu: bàn phím iPhone tự đổi ' thành ’ thì không tính.
    final accented = v.text.contains(RegExp('[\u00C0-\u1EF9]'));
    if (accented != _vietnameseIme) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _vietnameseIme = accented);
      });
    }
    final max = lettersOf(_word.word).length;
    final text = letters.length > max ? letters.substring(0, max) : letters;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _check() {
    if (_checked) return;
    _focus.unfocus();
    setState(() {
      _checked = true;
      if (_correct) _right++;
    });
  }

  Future<void> _continue() async {
    if (!_checked) return;
    if (_index < _words.length - 1) {
      setState(() {
        _index++;
        _checked = false;
        _vietnameseIme = false;
        _input.clear();
      });
      _say();
      return;
    }
    await widget.repository.saveStepScore(
      widget.lesson.id,
      'dictation',
      _right * 100 ~/ _words.length,
    );
    if (mounted) setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) {
    final n = _words.length;
    if (_finished) {
      return _StepResult(
        pose: _right * 2 >= n ? CatPose.yay : CatPose.sit,
        title: 'Xong phần nghe viết!',
        message: _right == n
            ? 'Bạn viết đúng tất cả các từ'
            : 'Làm lại vài lần tai sẽ quen dần',
        stats: [('$_right/$n', 'từ viết đúng')],
        primary: ('Về lộ trình', null),
        secondary: ('Làm lại', LessonStep.dictation),
      );
    }
    final t = Theme.of(context).textTheme;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final count = lettersOf(_word.word).length;
    return _StepScaffold(
      done: _index + (_checked ? 1 : 0),
      position: _index + 1,
      total: n,
      confirmExit: _index > 0 || _checked,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        children: [
          Text(
            'Nghe rồi gõ lại từ',
            style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
          SizedBox(height: typing ? 10 : 24),
          // Bàn phím mở thì cất mèo đi cho đỡ chật.
          Row(
            children: [
              if (!typing) ...[
                const ExcludeSemantics(
                  child: CatImage(CatPose.sit, height: 140),
                ),
                const SizedBox(width: 16),
              ],
              Expanded(child: _listenButtons(context, typing)),
            ],
          ),
          SizedBox(height: typing ? 16 : 32),
          _LetterBoxes(
            word: _word.word,
            input: _input,
            focus: _focus,
            checked: _checked,
            formatter: TextInputFormatter.withFunction(_onlyLetters),
            onChanged: () => setState(() {}),
            onSubmitted: () {
              if (_input.text.isNotEmpty) _check();
            },
          ),
          const SizedBox(height: 12),
          Text(
            _vietnameseIme
                ? 'Bạn đang bật bộ gõ tiếng Việt, hãy chuyển sang tiếng Anh'
                : 'Từ này có $count chữ cái',
            textAlign: TextAlign.center,
            style: t.labelMedium?.copyWith(
              color: _vietnameseIme ? _amberText : null,
            ),
          ),
        ],
      ),
      bottom: _checked
          ? _Feedback(
              right: _correct,
              answer: _word.word,
              note: '${_word.ipa} · ${_word.meaningVi}',
              button: _index == n - 1 ? 'Xem kết quả' : 'Từ tiếp',
              onNext: _continue,
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!typing)
                    TextButton(
                      onPressed: () {
                        _input.clear();
                        _check();
                      },
                      child: const Text('Xem đáp án'),
                    ),
                  LipButton(
                    'Kiểm tra',
                    onPressed: _input.text.isEmpty ? null : _check,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _listenButtons(BuildContext context, bool typing) {
    final radius = BorderRadius.circular(typing ? 18 : 26);
    final play = Semantics(
      button: true,
      label: 'Nghe từ',
      child: Container(
        padding: const EdgeInsets.only(bottom: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF14592F),
          borderRadius: radius,
        ),
        child: Material(
          color: AppColors.primaryGreen,
          borderRadius: radius,
          child: InkWell(
            key: const ValueKey('dictation-play'),
            borderRadius: radius,
            onTap: _say,
            child: SizedBox(
              height: typing ? 48 : 80,
              width: double.infinity,
              child: Icon(
                Icons.volume_up,
                color: AppColors.white,
                size: typing ? 28 : 40,
              ),
            ),
          ),
        ),
      ),
    );
    final slow = TextButton.icon(
      style: TextButton.styleFrom(
        backgroundColor: AppColors.lightMint,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      onPressed: () => _say(slow: true),
      icon: const Icon(Icons.slow_motion_video, size: 20),
      label: const Text('Nghe chậm'),
    );
    return typing
        ? Row(
            children: [
              Expanded(child: play),
              const SizedBox(width: 12),
              Expanded(child: slow),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [play, const SizedBox(height: 12), slow],
          );
  }
}

/// Mỗi chữ cái một ô; dấu cách và dấu nháy hiện sẵn. Ô nhập thật nằm trong
/// suốt phía trên nên bấm vào đâu cũng mở bàn phím.
class _LetterBoxes extends StatelessWidget {
  final String word;
  final TextEditingController input;
  final FocusNode focus;
  final bool checked;
  final TextInputFormatter formatter;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  const _LetterBoxes({
    required this.word,
    required this.input,
    required this.focus,
    required this.checked,
    required this.formatter,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final parts = word.split(' ');
    final longest = parts.map((p) => p.length).reduce(max);
    return LayoutBuilder(
      builder: (context, box) {
        // Từ dài thì thu khe lại để chữ trong ô còn đọc được.
        final gap = longest > 10 ? 3.0 : 6.0;
        final size = min(46.0, (box.maxWidth - gap * (longest - 1)) / longest);
        var k = 0;
        return Stack(
          children: [
            ExcludeSemantics(
              child: Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 20,
                  runSpacing: 10,
                  children: [
                    for (final p in parts)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: gap,
                        children: [
                          for (final ch in p.split(''))
                            lettersOf(ch).isEmpty
                                ? SizedBox(
                                    width: size / 2,
                                    child: Text(
                                      ch,
                                      textAlign: TextAlign.center,
                                      style: _style(context, size),
                                    ),
                                  )
                                : _box(context, size, ch, k++),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                alwaysIncludeSemantics: true,
                child: TextField(
                  controller: input,
                  focusNode: focus,
                  readOnly: checked,
                  expands: true,
                  maxLines: null,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  // Kiểu bàn phím này không gợi ý từ nên không lộ đáp án.
                  keyboardType: TextInputType.visiblePassword,
                  inputFormatters: [formatter],
                  decoration: const InputDecoration(
                    labelText: 'Gõ từ bạn nghe được',
                  ),
                  onChanged: (_) => onChanged(),
                  onSubmitted: (_) => onSubmitted(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  TextStyle? _style(BuildContext context, double size) =>
      Theme.of(context).textTheme.titleLarge?.copyWith(
        fontSize: (size * .62).clamp(14, 26),
        fontWeight: FontWeight.w900,
      );

  Widget _box(BuildContext context, double size, String expected, int i) {
    final typed = input.text.length > i ? input.text[i].toLowerCase() : null;
    final wrong = checked && typed != expected.toLowerCase();
    final active = !checked && input.text.length == i;
    final (bg, edge) = wrong
        ? (_wrongBg, const Color(0xFFE59A9A))
        : typed != null
        ? (AppColors.lightMint, leafGreen)
        : (AppColors.white, active ? leafGreen : _lip);
    return SizedBox(
      width: size,
      height: max(size * 1.2, 40),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(size * .3),
          border: Border.all(color: edge, width: 2),
        ),
        child: Center(
          child: active
              ? SizedBox(
                  width: 2,
                  height: size * .5,
                  child: const ColoredBox(color: AppColors.primaryGreen),
                )
              : MediaQuery.withNoTextScaling(
                  child: Text(
                    typed ?? '',
                    style: _style(
                      context,
                      size,
                    )?.copyWith(color: wrong ? _wrongText : null),
                  ),
                ),
        ),
      ),
    );
  }
}
