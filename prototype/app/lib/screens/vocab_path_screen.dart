import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../data/mock_repository.dart';
import '../models/labels.dart';
import '../models/learning.dart';
import 'vocab_step_screens.dart';

/// Lộ trình từ vựng của một trình độ (LEARN-02): con đường qua đồng cỏ, mỗi
/// nút là một bài. Bấm bài thì mở bảng 3 bước Học thẻ, Luyện tập, Nghe viết.
class VocabPathScreen extends StatefulWidget {
  final MockRepository repository;
  final String level;

  /// Mở sẵn bảng của bài này (đi từ tab Lịch sử).
  final String? openLessonId;

  const VocabPathScreen({
    super.key,
    required this.repository,
    required this.level,
    this.openLessonId,
  });

  @override
  State<VocabPathScreen> createState() => _VocabPathScreenState();
}

/// Khoảng cách dọc giữa hai bài và từ mép trên tới bài đầu.
const _pitch = 180.0;
const _firstNode = 176.0;

class _VocabPathScreenState extends State<VocabPathScreen> {
  final _scroll = ScrollController();
  List<VocabLesson> _lessons = const [];
  Map<String, int> _progress = const {};

  @override
  void initState() {
    super.initState();
    _load(first: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  VocabProgress _of(int i) => VocabProgress.of(_progress, _lessons[i]);

  /// Bài đang học: bài đầu tiên chưa qua luyện tập (xong hết thì là bài cuối).
  int get _current {
    final i = _lessons.indexWhere(
      (l) => !VocabProgress.of(_progress, l).quizPassed,
    );
    return i < 0 ? _lessons.length - 1 : i;
  }

  Future<void> _load({bool first = false}) async {
    final path = await widget.repository.getLearningPath();
    final progress = await widget.repository.getLearningProgress();
    if (!mounted) return;
    setState(() {
      _lessons = path.vocabLessons
          .where((l) => l.level == widget.level)
          .toList();
      _progress = Map.of(progress);
    });
    if (!first || _lessons.isEmpty) return;
    final open = _lessons.indexWhere((l) => l.id == widget.openLessonId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = (open >= 0 ? open : _current) * _pitch - _pitch;
      _scroll.jumpTo(target.clamp(0, _scroll.position.maxScrollExtent));
      if (open >= 0) _openLesson(open);
    });
  }

  Future<void> _openLesson(int i) async {
    if (!isUnlocked(_lessons, i, _progress)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Xong bài “${_lessons[i - 1].titleVi}” trước đã nhé'),
          ),
        );
      return;
    }
    final navigator = Navigator.of(context);
    var step = await showModalBottomSheet<LessonStep>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _StepSheet(lesson: _lessons[i], number: i + 1, progress: _of(i)),
    );
    // Màn học trả về bước muốn làm tiếp (hoặc làm lại); null là về lộ trình.
    while (step != null && mounted) {
      step = await navigator.push<LessonStep>(
        MaterialPageRoute(
          builder: (_) => switch (step!) {
            LessonStep.cards => VocabCardsScreen(
              repository: widget.repository,
              lesson: _lessons[i],
            ),
            LessonStep.quiz => VocabQuizScreen(
              repository: widget.repository,
              lesson: _lessons[i],
              next: i + 1 < _lessons.length ? _lessons[i + 1] : null,
            ),
            LessonStep.dictation => VocabDictationScreen(
              repository: widget.repository,
              lesson: _lessons[i],
            ),
          },
        ),
      );
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: _meadowLight,
      body: _lessons.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, box) {
                final geo = _Geometry(
                  width: box.maxWidth,
                  firstY: top + _firstNode,
                  count: _lessons.length,
                );
                final height = max(
                  box.maxHeight,
                  geo.node(_lessons.length - 1).dy + 170,
                );
                final current = _current;
                return Stack(
                  children: [
                    SingleChildScrollView(
                      controller: _scroll,
                      child: SizedBox(
                        width: box.maxWidth,
                        height: height,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _MeadowPainter(geo, current),
                              ),
                            ),
                            Positioned(
                              left: geo.catCenter(current).dx - 57,
                              top: geo.catCenter(current).dy - 66,
                              child: const ExcludeSemantics(
                                child: CatImage(CatPose.sit, height: 132),
                              ),
                            ),
                            for (var i = 0; i < _lessons.length; i++)
                              Positioned(
                                left: geo.node(i).dx - 75,
                                top: geo.node(i).dy - 55,
                                width: 150,
                                child: _LessonNode(
                                  lesson: _lessons[i],
                                  number: i + 1,
                                  progress: _of(i),
                                  unlocked: isUnlocked(_lessons, i, _progress),
                                  onTap: () => _openLesson(i),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: top + 8,
                      left: 16,
                      right: 16,
                      child: _header(context),
                    ),
                  ],
                );
              },
            ),
    );
  }

  /// Thẻ nổi ghim trên cùng, con đường trượt bên dưới khi cuộn.
  Widget _header(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final done = _lessons
        .where((l) => VocabProgress.of(_progress, l).quizPassed)
        .length;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        padding: const EdgeInsets.fromLTRB(10, 10, 18, 12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [BoxShadow(color: _treeShade, offset: Offset(0, 5))],
        ),
        child: Row(
          children: [
            IconButton.filled(
              tooltip: 'Quay lại',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.lightMint,
                foregroundColor: AppColors.primaryGreen,
                minimumSize: const Size.square(44),
              ),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Trình độ ${Labels.levels[widget.level]?.toLowerCase() ?? widget.level}',
                    style: t.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(child: StepBar(done / _lessons.length)),
                      const SizedBox(width: 10),
                      Text(
                        '$done/${_lessons.length} bài',
                        style: t.labelMedium?.copyWith(
                          color: AppColors.primaryGreen,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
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

/// Vị trí các bài trên màn: hai cột so le. Màn rộng thì lộ trình nằm giữa.
class _Geometry {
  final double width;
  final double firstY;
  final int count;

  const _Geometry({
    required this.width,
    required this.firstY,
    required this.count,
  });

  double get _w => min(width, 480);
  double get _left => (width - _w) / 2;

  double column(bool right) => _left + _w * (right ? .695 : .305);
  static bool isRight(int i) => i.isOdd;

  Offset node(int i) => Offset(column(isRight(i)), firstY + i * _pitch);

  /// Mèo ngồi ở cột trống, ngang bài đang học.
  Offset catCenter(int i) => Offset(
    isRight(i) ? _left + _w * .205 : _left + _w * .795,
    node(i).dy + 26,
  );

  @override
  bool operator ==(Object other) =>
      other is _Geometry &&
      other.width == width &&
      other.firstY == firstY &&
      other.count == count;

  @override
  int get hashCode => Object.hash(width, firstY, count);
}

// Màu của cảnh nền, chỉ dùng ở màn này.
const _meadowLight = Color(0xFFDDF4E2);
const _meadowDark = Color(0xFFD0EED7);
const _roadColor = Color(0xFFFFFBEF);
const _roadShade = Color(0xFFBFE3C7);
const _treeShade = Color(0xFFB5E0BE);
const _leafLight = Color(0xFF7FCF90);
const _leafDark = Color(0xFF66BD79);
const _pawAhead = Color(0xFFE0D8BC);
const _yarn = Color(0xFFF7A6B3);
const _yarnLine = Color(0xFFE27C8E);

/// Vẽ đồng cỏ, con đường, vết chân mèo và cuộn len. Cây cỏ lặp theo hàng nên
/// thêm bài không phải vẽ thêm.
class _MeadowPainter extends CustomPainter {
  final _Geometry geo;
  final int current;

  const _MeadowPainter(this.geo, this.current);

  static Paint _fill(Color c) => Paint()..color = c;
  static Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _fill(_meadowLight));
    _hills(canvas, size);

    // Con đường đi qua từng bài rồi dừng ở bài cuối.
    final start = Offset(geo.column(true), geo.firstY - _pitch);
    final stops = [start, for (var i = 0; i < geo.count; i++) geo.node(i)];
    final road = Path()
      ..moveTo(start.dx, min(start.dy, 0) - 60)
      ..lineTo(start.dx, start.dy);
    for (var i = 1; i < stops.length; i++) {
      final a = stops[i - 1], b = stops[i];
      road.cubicTo(a.dx, a.dy + 90, b.dx, b.dy - 90, b.dx, b.dy);
    }
    canvas.drawPath(road.shift(const Offset(0, 5)), _line(_roadShade, 66));
    canvas.drawPath(road, _line(_roadColor, 60));
    for (var i = 1; i < stops.length; i++) {
      // Đoạn đã đi thì vết chân xanh. Đoạn đầu chỉ vẽ phần dưới thẻ tiêu đề.
      _trail(
        canvas,
        stops[i - 1],
        stops[i],
        i - 1 <= current ? AppColors.secondaryGreen : _pawAhead,
        i == 1 ? const [.62, .7] : const [.47, .55, .63, .71],
      );
    }

    _scenery(canvas, size);
    _yarnBall(canvas);
  }

  void _hills(Canvas canvas, Size size) {
    final w = size.width;
    for (var y = 240.0; y < size.height; y += 350) {
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..quadraticBezierTo(w * .25, y - 55, w * .53, y + 14)
          ..quadraticBezierTo(w * .8, y + 80, w, y)
          ..lineTo(w, y + 200)
          ..quadraticBezierTo(w * .7, y + 160, w * .4, y + 215)
          ..quadraticBezierTo(w * .2, y + 245, 0, y + 195)
          ..close(),
        _fill(_meadowDark),
      );
    }
  }

  /// Vết chân mèo so le hai bên giữa đường, ở các vị trí [ts] của đoạn a → b.
  void _trail(Canvas canvas, Offset a, Offset b, Color color, List<double> ts) {
    final c1 = a + const Offset(0, 90), c2 = b - const Offset(0, 90);
    for (final (i, t) in ts.indexed) {
      final m = 1 - t;
      final p =
          a * (m * m * m) +
          c1 * (3 * m * m * t) +
          c2 * (3 * m * t * t) +
          b * (t * t * t);
      final d =
          (c1 - a) * (m * m) + (c2 - c1) * (2 * m * t) + (b - c2) * (t * t);
      final side = Offset.fromDirection(d.direction + pi / 2, i.isOdd ? 9 : -9);
      canvas
        ..save()
        ..translate(p.dx + side.dx, p.dy + side.dy)
        ..rotate(d.direction + pi / 2);
      _paw(canvas, _fill(color));
      canvas.restore();
    }
  }

  static void _paw(Canvas canvas, Paint paint) {
    canvas.drawPath(
      Path()
        ..moveTo(0, -1.5)
        ..cubicTo(4.5, -1.5, 7.5, 3, 6.5, 6)
        ..cubicTo(5.5, 8.8, 2.5, 7.3, 0, 7.3)
        ..cubicTo(-2.5, 7.3, -5.5, 8.8, -6.5, 6)
        ..cubicTo(-7.5, 3, -4.5, -1.5, 0, -1.5),
      paint,
    );
    for (final (x, y, r) in const [
      (-7.0, -2.5, -.49),
      (-2.6, -6.3, -.14),
      (2.6, -6.3, .14),
      (7.0, -2.5, .49),
    ]) {
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(r)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: 4.6, height: 6.4),
          paint,
        )
        ..restore();
    }
  }

  /// Mỗi hàng có cây hoặc hoa ở cột trống; hàng có mèo thì chừa ra.
  void _scenery(Canvas canvas, Size size) {
    final rows = ((size.height - geo.firstY) / _pitch).ceil();
    for (var i = 0; i < rows; i++) {
      final y = geo.firstY + i * _pitch;
      final right = !_Geometry.isRight(i);
      // Khoảng cách từ mép lộ trình vào trong, tính về phía cột trống.
      Offset at(double inset, double dy) => Offset(
        right ? geo._left + geo._w - inset : geo._left + inset,
        y + dy,
      );
      _tuft(canvas, at(geo._w - 34, -28));
      if (i == current) continue;
      switch (i % 4) {
        case 0:
          _tree(canvas, at(48, 0), 1);
          _flower(canvas, at(158, 50), AppColors.white, 1);
          _flower(canvas, at(140, 60), const Color(0xFFFFC2C9), .85);
        case 1:
          _bush(canvas, at(58, 10), .9);
          _flower(canvas, at(100, 56), const Color(0xFFFFC2C9), 1);
        case 2:
          _tree(canvas, at(56, -8), .9);
          _bush(canvas, at(134, 46), .6);
        default:
          _bush(canvas, at(48, -20), .8);
          _flower(canvas, at(96, 22), AppColors.white, 1);
          _flower(canvas, at(114, 12), const Color(0xFFFFC2C9), .8);
      }
    }
  }

  static void _tree(Canvas canvas, Offset at, double s) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(s)
      ..drawOval(const Rect.fromLTRB(-28, 28, 28, 40), _fill(_treeShade))
      ..drawRRect(
        RRect.fromLTRBR(-5, 10, 5, 35, const Radius.circular(4)),
        _fill(const Color(0xFFC49A6C)),
      )
      ..drawCircle(const Offset(-13, 2), 17, _fill(_leafDark))
      ..drawCircle(const Offset(14, 3), 16, _fill(_leafDark))
      ..drawCircle(const Offset(0, -12), 20, _fill(_leafLight))
      ..drawPath(
        Path()
          ..moveTo(-8, -16)
          ..quadraticBezierTo(-2, -24, 6, -19),
        _line(const Color(0xFFA9E2B5), 4),
      )
      ..restore();
  }

  static void _bush(Canvas canvas, Offset at, double s) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(s)
      ..drawOval(const Rect.fromLTRB(-31, 7, 31, 19), _fill(_treeShade))
      ..drawPath(
        Path()
          ..moveTo(-29, 11)
          ..cubicTo(-36, -3, -22, -14, -13, -9)
          ..cubicTo(-10, -24, 12, -24, 14, -9)
          ..cubicTo(25, -14, 35, -1, 28, 11)
          ..close(),
        _fill(_leafLight),
      )
      ..drawPath(
        Path()
          ..moveTo(-12, -1)
          ..quadraticBezierTo(-8, -6, -3, -2)
          ..moveTo(6, 2)
          ..quadraticBezierTo(11, -3, 16, 2),
        _line(_leafDark, 3),
      )
      ..restore();
  }

  static void _flower(Canvas canvas, Offset at, Color petal, double s) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(s)
      ..drawLine(
        const Offset(0, 4),
        const Offset(0, 15),
        _line(_leafDark, 2.5),
      );
    for (var k = 0; k < 5; k++) {
      canvas.drawCircle(
        Offset.fromDirection(k * 2 * pi / 5, 5),
        3.7,
        _fill(petal),
      );
    }
    canvas
      ..drawCircle(Offset.zero, 3, _fill(stepGold))
      ..restore();
  }

  static void _tuft(Canvas canvas, Offset p) {
    canvas.drawPath(
      Path()
        ..moveTo(p.dx - 6, p.dy)
        ..relativeQuadraticBezierTo(1, -7, -2, -10)
        ..moveTo(p.dx, p.dy)
        ..relativeLineTo(0, -13)
        ..moveTo(p.dx + 6, p.dy)
        ..relativeQuadraticBezierTo(-1, -7, 2, -10),
      _line(const Color(0xFF9AD8A6), 3),
    );
  }

  /// Bóng dưới chân mèo, cuộn len và sợi len nối vào bài đang học.
  void _yarnBall(Canvas canvas) {
    final cat = geo.catCenter(current), node = geo.node(current);
    final dir = _Geometry.isRight(current) ? 1.0 : -1.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: cat + const Offset(0, 58),
        width: 128,
        height: 18,
      ),
      _fill(_treeShade),
    );
    final ball = cat + Offset(dir * 69, 45);
    Offset p(double x, double y) => ball + Offset(dir * x, y);
    final loop1 = p(50, -9),
        loop2 = p(38, -5),
        end = node + Offset(-dir * 22, 24);
    final c = [
      p(40, 19),
      p(54, 7),
      p(46, -23),
      p(30, -17),
      p(48, 9),
      p(78, -23),
    ];
    canvas.drawPath(
      Path()
        ..moveTo(p(12, 8).dx, p(12, 8).dy)
        ..cubicTo(c[0].dx, c[0].dy, c[1].dx, c[1].dy, loop1.dx, loop1.dy)
        ..cubicTo(c[2].dx, c[2].dy, c[3].dx, c[3].dy, loop2.dx, loop2.dy)
        ..cubicTo(c[4].dx, c[4].dy, c[5].dx, c[5].dy, end.dx, end.dy),
      _line(const Color(0xFFF08FA0), 3.5),
    );
    canvas
      ..save()
      ..translate(ball.dx, ball.dy)
      ..clipPath(
        Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 17)),
      )
      ..drawCircle(Offset.zero, 17, _fill(_yarn))
      ..scale(17 / 24);
    final strand = _line(_yarnLine, 1.9);
    for (final q in const [
      [-22.0, -9.0, -2.0, -24.0, 19.0, -14.5],
      [-23.5, -2.0, -2.0, -18.0, 22.5, -7.0],
      [-23.5, 5.0, -4.0, -11.0, 14.0, -3.0],
      [-21.0, 11.5, -8.0, 1.0, 4.0, 1.0],
      [-15.0, 18.5, -7.0, -1.0, 23.5, 2.0],
      [-8.0, 22.5, 0.0, 5.0, 23.0, 8.5],
      [1.0, 24.0, 7.0, 12.0, 20.0, 14.0],
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(q[0], q[1])
          ..quadraticBezierTo(q[2], q[3], q[4], q[5]),
        strand,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MeadowPainter old) =>
      old.geo != geo || old.current != current;
}

/// Nút tròn của một bài, vòng 3 khúc ứng với 3 bước, nhãn tên bài bên dưới.
class _LessonNode extends StatelessWidget {
  final VocabLesson lesson;
  final int number;
  final VocabProgress progress;
  final bool unlocked;
  final VoidCallback onTap;

  const _LessonNode({
    required this.lesson,
    required this.number,
    required this.progress,
    required this.unlocked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = progress;
    final status = p.quizPassed
        ? 'Đã xong'
        : p.cardsDone
        ? 'Chờ luyện tập'
        : p.started
        ? '${p.cardsSeen}/${p.totalCards} thẻ'
        : '${p.totalCards} từ';
    final (IconData, Color)? badge = !unlocked
        ? (Icons.lock, const Color(0xFF6C857A))
        : p.quizPassed
        ? (Icons.check, AppColors.primaryGreen)
        : null;

    return Semantics(
      button: true,
      excludeSemantics: true,
      label:
          'Bài $number, ${lesson.titleVi}, '
          '${unlocked ? status : 'chưa mở'}',
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(40),
          // Mảng xám hình chữ nhật trên đồng cỏ trông như lỗi; chỉ giữ viền
          // chọn bằng bàn phím.
          hoverColor: Colors.transparent,
          highlightColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          onTap: onTap,
          child: Column(
            children: [
              SizedBox(
                width: 110,
                height: 110,
                child: CustomPaint(
                  painter: _CoinPainter(progress: p, unlocked: unlocked),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Labels.lessonIcons[lesson.icon],
                        size: 36,
                        color: unlocked
                            ? AppColors.white
                            : const Color(0xFF8FAF9A),
                      ),
                      if (badge != null)
                        Align(
                          alignment: const Alignment(.68, .6),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: badge.$2,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.white,
                                width: 3,
                              ),
                            ),
                            child: Icon(
                              badge.$1,
                              size: 15,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Text(
                      lesson.titleVi,
                      textAlign: TextAlign.center,
                      style: t.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    Text(
                      status,
                      style: t.labelMedium?.copyWith(
                        color: unlocked && p.started
                            ? AppColors.primaryGreen
                            : null,
                      ),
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

class _CoinPainter extends CustomPainter {
  final VocabProgress progress;
  final bool unlocked;

  const _CoinPainter({required this.progress, required this.unlocked});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    Paint fill(Color color) => Paint()..color = color;
    const r = 37.0;
    if (!unlocked) {
      canvas
        ..drawCircle(c + const Offset(0, 6), r, fill(const Color(0xFFB9DCC2)))
        ..drawCircle(c, r, fill(const Color(0xFFEDF6EF)));
      return;
    }
    // Vòng 3 khúc: Học thẻ (đầy dần theo số thẻ), Luyện tập, Nghe viết.
    final parts = [
      (progress.cardsSeen / progress.totalCards).clamp(0.0, 1.0),
      progress.quizPassed ? 1.0 : 0.0,
      progress.dictationDone ? 1.0 : 0.0,
    ];
    final rect = Rect.fromCircle(center: c + const Offset(0, 2), radius: 50);
    const sweep = 2 * pi / 3 - .26;
    for (final (k, part) in parts.indexed) {
      final from = -pi / 2 + k * 2 * pi / 3 + .13;
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, from, sweep, false, line..color = AppColors.white);
      if (part > 0) {
        canvas.drawArc(rect, from, sweep * part, false, line..color = stepGold);
      }
    }
    canvas
      ..drawCircle(c + const Offset(0, 6), r, fill(AppColors.primaryGreen))
      ..drawCircle(c, r, fill(leafGreen))
      ..drawArc(
        Rect.fromCircle(center: c, radius: 29),
        pi + .5,
        .75,
        false,
        Paint()
          ..color = AppColors.secondaryGreen
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
  }

  @override
  bool shouldRepaint(_CoinPainter old) =>
      old.unlocked != unlocked || old.progress != progress;
}

/// Bảng chọn bước của một bài (LEARN-03), mèo ngồi trên mép.
class _StepSheet extends StatelessWidget {
  final VocabLesson lesson;
  final int number;
  final VocabProgress progress;

  const _StepSheet({
    required this.lesson,
    required this.number,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = progress;
    final n = p.totalCards;
    final quizCount = min(10, n);
    final next = !p.cardsDone
        ? LessonStep.cards
        : !p.quizPassed
        ? LessonStep.quiz
        : LessonStep.dictation;
    final (label, hint) = switch (next) {
      LessonStep.cards => (
        p.started ? 'Học tiếp' : 'Bắt đầu học',
        'Xem hết $n thẻ để mở hai phần còn lại',
      ),
      LessonStep.quiz => (
        'Luyện tập',
        'Đúng từ $quizPassPercent% để mở bài sau',
      ),
      LessonStep.dictation => (
        p.dictationDone ? 'Nghe viết lại' : 'Nghe viết',
        'Bạn đã xong bài này, luyện thêm cho nhớ lâu',
      ),
    };
    void go(LessonStep s) => Navigator.of(context).pop(s);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Padding(
          padding: EdgeInsets.only(right: 24),
          child: ExcludeSemantics(child: CatImage(CatPose.sit, height: 120)),
        ),
        Flexible(
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      lesson.titleVi,
                      style: t.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text('Bài $number · $n từ', style: t.bodyMedium),
                    const SizedBox(height: 14),
                    _StepTile(
                      icon: Icons.style,
                      title: 'Học thẻ',
                      subtitle: p.cardsDone
                          ? 'Đã xem hết $n thẻ'
                          : p.started
                          ? 'Đã xem ${p.cardsSeen}/$n thẻ'
                          : '$n thẻ từ vựng',
                      done: p.cardsDone,
                      onTap: () => go(LessonStep.cards),
                    ),
                    _StepTile(
                      icon: Icons.checklist,
                      title: 'Luyện tập',
                      subtitle: p.quizBest == null
                          ? '$quizCount câu trắc nghiệm'
                          : 'Cao nhất ${p.quizBest}%',
                      done: p.quizPassed,
                      onTap: p.cardsDone ? () => go(LessonStep.quiz) : null,
                    ),
                    _StepTile(
                      icon: Icons.headphones,
                      title: 'Nghe viết',
                      subtitle: p.dictationBest == null
                          ? 'Nghe rồi gõ lại từ'
                          : 'Cao nhất ${p.dictationBest}%',
                      done: p.dictationDone,
                      onTap: p.cardsDone
                          ? () => go(LessonStep.dictation)
                          : null,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hint,
                      textAlign: TextAlign.center,
                      style: t.labelMedium,
                    ),
                    const SizedBox(height: 12),
                    LipButton(label, onPressed: () => go(next)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Một bước trong bảng; [onTap] null là chưa mở.
class _StepTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool done;
  final VoidCallback? onTap;

  const _StepTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.done,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final open = onTap != null;
    const grey = Color(0xFF6C857A);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        enabled: open,
        hint: open ? null : 'Chưa mở',
        child: Material(
          color: open ? _meadowLight : const Color(0xFFF3F7F4),
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: open ? leafGreen : const Color(0xFFE1ECE5),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, color: open ? AppColors.white : grey),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: t.titleMedium?.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: open ? null : AppColors.textMuted,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: t.labelMedium?.copyWith(
                            color: open ? AppColors.primaryGreen : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!open)
                    const Icon(Icons.lock, color: grey, size: 20)
                  else if (done)
                    const Icon(
                      Icons.check_circle,
                      color: AppColors.primaryGreen,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
