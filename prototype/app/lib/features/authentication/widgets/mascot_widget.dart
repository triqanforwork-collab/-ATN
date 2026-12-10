import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../animations/mascot_animation.dart';

const Color _mascotOutline = Color(0xFF287D4C);
const Color _innerEarMint = Color(0xFFA3E4B5);
const Color _capDarkGreen = Color(0xFF1E7E47);
const Color _capTopGreen = Color(0xFF269B59);
const Color _mouthCoral = Color(0xFFE86B6B);
const Color _sparkGold = Color(0xFFF5B73B);

/// Tỉ lệ chiều cao trên chiều rộng của khung vẽ linh vật mèo tốt nghiệp.
const double kMascotAspectRatio = 0.86;

/// Phần thân trên, đuôi xanh, tai, đầu mèo và lớp mũ tốt nghiệp tách riêng.
/// Mũ tốt nghiệp có chuyển động phụ nhẹ (lắc tua mũ, nhún theo biểu cảm).
class WeeSayMascotHead extends StatefulWidget {
  final MascotExpression expression;

  /// Vị trí nhìn ngang [-1.0, 1.0] khi đang focus vào ô Email.
  final double lookProgress;

  /// Mức độ mở miệng vui vẻ khi đang gõ Email [0.0, 1.0].
  final double emailTypingEnergy;

  final double width;
  final VoidCallback? onTap;

  /// Nháy mắt định kỳ khi đứng yên. Tắt ở thẻ chính các tab để linh vật chỉ
  /// động một lần khi vào tab, không động liên tục.
  final bool blink;

  const WeeSayMascotHead({
    super.key,
    required this.expression,
    this.lookProgress = 0.0,
    this.emailTypingEnergy = 0.0,
    this.width = 230,
    this.onTap,
    this.blink = true,
  });

  @override
  State<WeeSayMascotHead> createState() => _WeeSayMascotHeadState();
}

class _WeeSayMascotHeadState extends State<WeeSayMascotHead>
    with TickerProviderStateMixin {
  late final AnimationController _blinkController;
  late final AnimationController _actionController;
  late final AnimationController _lookController;
  late final AnimationController _lookDownController;
  late final AnimationController _mouthOpenController;
  late final AnimationController _capTasselController;
  Timer? _blinkTimer;

  double _fromLookX = 0.0;
  double _toLookX = 0.0;

  @override
  void initState() {
    super.initState();

    _blinkController = AnimationController(
      vsync: this,
      duration: MascotAnimations.blinkDuration,
    );
    _actionController = AnimationController(
      vsync: this,
      duration: MascotAnimations.waveDuration,
    );
    _lookController = AnimationController(
      vsync: this,
      duration: MascotAnimations.lookDuration,
      value: 1.0,
    );
    _lookDownController = AnimationController(
      vsync: this,
      duration: MascotAnimations.lookDuration,
    );
    _mouthOpenController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _capTasselController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );

    _fromLookX = widget.lookProgress;
    _toLookX = widget.lookProgress;

    _scheduleBlink();
    _syncStateAnimations(isInit: true);
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    if (!widget.blink) return;
    _blinkTimer = Timer.periodic(MascotAnimations.blinkInterval, (_) async {
      if (!mounted) return;
      if (widget.expression == MascotExpression.idle ||
          widget.expression == MascotExpression.looking ||
          widget.expression == MascotExpression.peeking) {
        await _blinkController.forward();
        if (mounted) {
          await _blinkController.reverse();
        }
      }
    });
  }

  @override
  void didUpdateWidget(covariant WeeSayMascotHead oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.lookProgress != widget.lookProgress ||
        oldWidget.expression != widget.expression) {
      final targetX = widget.expression == MascotExpression.looking
          ? widget.lookProgress.clamp(-1.0, 1.0)
          : 0.0;
      _fromLookX = _currentLookX;
      _toLookX = targetX;
      _lookController.forward(from: 0);
      _capTasselController.forward(from: 0);
    }

    if (oldWidget.expression != widget.expression ||
        oldWidget.emailTypingEnergy != widget.emailTypingEnergy) {
      _syncStateAnimations();
    }
  }

  double get _currentLookX {
    final t = MascotAnimations.defaultCurve.transform(_lookController.value);
    return _fromLookX + (_toLookX - _fromLookX) * t;
  }

  void _syncStateAnimations({bool isInit = false}) {
    final bool shouldLookDown =
        widget.expression == MascotExpression.looking ||
        widget.expression == MascotExpression.peeking;

    if (shouldLookDown) {
      if (isInit) {
        _lookDownController.value = 1.0;
      } else {
        _lookDownController.forward();
      }
    } else {
      _lookDownController.reverse();
    }

    final bool shouldOpenMouth =
        widget.expression == MascotExpression.looking &&
        widget.emailTypingEnergy > 0.1;
    if (shouldOpenMouth) {
      _mouthOpenController.animateTo(widget.emailTypingEnergy.clamp(0.0, 1.0));
    } else {
      _mouthOpenController.reverse();
    }

    if (widget.expression == MascotExpression.greeting) {
      _actionController.duration = MascotAnimations.waveDuration;
      _actionController.repeat(reverse: true);
    } else if (widget.expression == MascotExpression.success) {
      _actionController.duration = MascotAnimations.celebrateDuration;
      _actionController.repeat(reverse: true);
    } else if (widget.expression == MascotExpression.surprise) {
      _actionController.duration = const Duration(milliseconds: 280);
      _actionController.forward(from: 0);
    } else {
      _actionController.stop();
      _actionController.value = 0;
    }
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _blinkController.dispose();
    _actionController.dispose();
    _lookController.dispose();
    _lookDownController.dispose();
    _mouthOpenController.dispose();
    _capTasselController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.width * kMascotAspectRatio;
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _blinkController,
          _actionController,
          _lookController,
          _lookDownController,
          _mouthOpenController,
          _capTasselController,
        ]),
        builder: (context, _) {
          final lookX = _currentLookX;
          final lookDown = MascotAnimations.defaultCurve.transform(
            _lookDownController.value,
          );

          final bounceY = widget.expression == MascotExpression.success
              ? -6.0 * Curves.easeInOut.transform(_actionController.value)
              : widget.expression == MascotExpression.surprise
              ? -5.0 * math.sin(_actionController.value * math.pi)
              : 0.0;

          final headTilt = lookX * 0.045;
          final capPopY = widget.expression == MascotExpression.success
              ? -3.0 * Curves.easeInOut.transform(_actionController.value)
              : widget.expression == MascotExpression.surprise
              ? -4.5 * math.sin(_actionController.value * math.pi)
              : 0.0;
          final tasselSway =
              math.sin(_capTasselController.value * math.pi * 2) *
                  (1.0 - _capTasselController.value) *
                  0.14 -
              lookX * 0.09 +
              (widget.expression == MascotExpression.success
                  ? math.sin(_actionController.value * math.pi) * 0.08
                  : 0.0);

          return Transform.translate(
            offset: Offset(0, bounceY),
            child: Transform.rotate(
              angle: headTilt,
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: widget.width,
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Lớp 1: Đuôi xanh, thân/cổ trắng, tai và đầu mèo.
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _MascotHeadPainter(
                          expression: widget.expression,
                          lookX: lookX,
                          lookDown: lookDown,
                          mouthOpen: _mouthOpenController.value,
                          blinkValue: _blinkController.value,
                          actionValue: _actionController.value,
                        ),
                      ),
                    ),

                    // Lớp 2: Mũ tốt nghiệp tách lớp riêng để nhún và đung đưa tua mũ độc lập.
                    Positioned.fill(
                      child: Transform.translate(
                        offset: Offset(-lookX * 3.0, capPopY - lookDown * 1.5),
                        child: CustomPaint(
                          painter: _GraduationCapPainter(
                            tasselSway: tasselSway,
                            extraTilt:
                                widget.expression == MascotExpression.greeting
                                ? math.sin(_actionController.value * math.pi) *
                                      0.025
                                : 0.0,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Lớp tiền cảnh vẽ khăn quàng WS ôm sát cổ mèo và hai bàn tay tương tác.
class WeeSayMascotForeground extends StatefulWidget {
  final MascotExpression expression;
  final double width;
  final double cardTopOffset;
  final VoidCallback? onTap;

  const WeeSayMascotForeground({
    super.key,
    required this.expression,
    this.width = 230,
    this.cardTopOffset = 152,
    this.onTap,
  });

  @override
  State<WeeSayMascotForeground> createState() => _WeeSayMascotForegroundState();
}

class _WeeSayMascotForegroundState extends State<WeeSayMascotForeground>
    with TickerProviderStateMixin {
  late final AnimationController _coverController;
  late final AnimationController _peekController;
  late final AnimationController _actionController;

  @override
  void initState() {
    super.initState();
    _coverController = AnimationController(
      vsync: this,
      duration: MascotAnimations.armCoverDuration,
    );
    _peekController = AnimationController(
      vsync: this,
      duration: MascotAnimations.peekDuration,
    );
    _actionController = AnimationController(
      vsync: this,
      duration: MascotAnimations.celebrateDuration,
    );
    _syncControllers();
  }

  @override
  void didUpdateWidget(covariant WeeSayMascotForeground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expression != widget.expression) {
      _syncControllers();
    }
  }

  void _syncControllers() {
    final bool isCovering =
        widget.expression == MascotExpression.password ||
        widget.expression == MascotExpression.peeking;

    if (isCovering) {
      _coverController.forward();
    } else {
      _coverController.reverse();
    }

    if (widget.expression == MascotExpression.peeking) {
      _peekController.forward();
    } else {
      _peekController.reverse();
    }

    if (widget.expression == MascotExpression.greeting ||
        widget.expression == MascotExpression.success) {
      _actionController.duration =
          widget.expression == MascotExpression.greeting
          ? MascotAnimations.waveDuration
          : MascotAnimations.celebrateDuration;
      _actionController.repeat(reverse: true);
    } else {
      _actionController.stop();
      _actionController.value = 0;
    }
  }

  @override
  void dispose() {
    _coverController.dispose();
    _peekController.dispose();
    _actionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.width * kMascotAspectRatio;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _coverController,
          _peekController,
          _actionController,
        ]),
        builder: (context, _) {
          final cover = Curves.easeOutCubic.transform(_coverController.value);
          final arcSwing = math.sin(_coverController.value * math.pi) * 0.08;
          final peek = Curves.easeOutCubic.transform(_peekController.value);
          final bounceY = widget.expression == MascotExpression.success
              ? -6.0 * Curves.easeInOut.transform(_actionController.value)
              : 0.0;

          return SizedBox(
            width: widget.width,
            height: height,
            child: CustomPaint(
              painter: _MascotForegroundPainter(
                expression: widget.expression,
                cardTopOffset: widget.cardTopOffset,
                coverProgress: cover,
                arcSwing: arcSwing,
                peekProgress: peek,
                actionValue: _actionController.value,
                neckBounceY: bounceY,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MascotHeadPainter extends CustomPainter {
  final MascotExpression expression;
  final double lookX;
  final double lookDown;
  final double mouthOpen;
  final double blinkValue;
  final double actionValue;

  _MascotHeadPainter({
    required this.expression,
    required this.lookX,
    required this.lookDown,
    required this.mouthOpen,
    required this.blinkValue,
    required this.actionValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outline = Paint()
      ..color = _mascotOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final whiteFill = Paint()
      ..color = AppColors.white
      ..style = PaintingStyle.fill;

    final earParallax = Offset(-lookX * w * 0.010, -lookDown * h * 0.008);
    final faceShift = Offset(lookX * w * 0.048, lookDown * h * 0.036);

    // 1. Đuôi xanh lá cong lên bên phải phía sau vai mèo.
    _drawGreenTail(canvas, w, h, outline);

    // 2. Phần cổ & vai trắng nối liền đầu với mép thẻ để yếm bám sát cổ.
    _drawNeckAndShoulders(canvas, w, h, whiteFill, outline);

    // 3. Hai tai mèo trắng + lòng tai xanh mint (không bị mũ che khuất).
    canvas.save();
    canvas.translate(earParallax.dx, earParallax.dy);
    _drawEars(canvas, w, h, whiteFill, outline);
    canvas.restore();

    // 4. Đầu mèo bo tròn có 2 bên má phúng phính nhỏ.
    _drawFluffyHead(canvas, w, h, whiteFill, outline);

    // 5. Má hồng, mắt, mũi và miệng dịch theo hướng nhìn.
    canvas.save();
    canvas.translate(faceShift.dx, faceShift.dy);
    _drawCheeks(canvas, w, h);
    _drawEyes(canvas, w, h, outline);
    _drawMouthAndNose(canvas, w, h, outline);
    canvas.restore();

    // 6. Các nét trang trí xung quanh mèo.
    _drawDecorations(canvas, w, h);
  }

  void _drawGreenTail(Canvas canvas, double w, double h, Paint outline) {
    final sway = expression == MascotExpression.success
        ? math.sin(actionValue * math.pi) * 6.0
        : 0.0;

    final tailPath = Path()
      ..moveTo(w * 0.67, h * 0.76)
      ..cubicTo(
        w * 0.83,
        h * 0.76,
        w * 0.90,
        h * 0.64 + sway,
        w * 0.87,
        h * 0.50 + sway,
      );

    // Đuôi xanh lá mềm mại cong vươn sang phải giống mẫu.
    canvas.drawPath(
      tailPath,
      Paint()
        ..color = _mascotOutline
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.095 + 5.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      tailPath,
      Paint()
        ..color = const Color(0xFF53BE7D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.095
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      tailPath,
      Paint()
        ..color = AppColors.secondaryGreen.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.038
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawNeckAndShoulders(
    Canvas canvas,
    double w,
    double h,
    Paint whiteFill,
    Paint outline,
  ) {
    final bodyPath = Path()
      ..moveTo(w * 0.25, h * 0.80)
      ..quadraticBezierTo(w * 0.27, h * 0.63, w * 0.36, h * 0.61)
      ..lineTo(w * 0.64, h * 0.61)
      ..quadraticBezierTo(w * 0.73, h * 0.63, w * 0.75, h * 0.80)
      ..close();

    canvas.drawPath(bodyPath, whiteFill);
    canvas.drawPath(bodyPath, outline);
  }

  void _drawEars(
    Canvas canvas,
    double w,
    double h,
    Paint whiteFill,
    Paint outline,
  ) {
    final innerPaint = Paint()
      ..color = _innerEarMint
      ..style = PaintingStyle.fill;

    // Tai trái neo sâu vào trong viền đầu để không bị hở góc khi đầu xoay parallax.
    final leftOuter = Path()
      ..moveTo(w * 0.275, h * 0.44)
      ..quadraticBezierTo(w * 0.19, h * 0.27, w * 0.225, h * 0.165)
      ..quadraticBezierTo(w * 0.265, h * 0.13, w * 0.325, h * 0.17)
      ..lineTo(w * 0.44, h * 0.29)
      ..close();
    canvas.drawPath(leftOuter, whiteFill);
    canvas.drawPath(leftOuter, outline);

    final leftInner = Path()
      ..moveTo(w * 0.265, h * 0.37)
      ..quadraticBezierTo(w * 0.225, h * 0.25, w * 0.265, h * 0.195)
      ..lineTo(w * 0.37, h * 0.275)
      ..close();
    canvas.drawPath(leftInner, innerPaint);

    // Tai phải neo sâu vào trong viền đầu.
    final rightOuter = Path()
      ..moveTo(w * 0.725, h * 0.44)
      ..quadraticBezierTo(w * 0.81, h * 0.27, w * 0.775, h * 0.165)
      ..quadraticBezierTo(w * 0.735, h * 0.13, w * 0.675, h * 0.17)
      ..lineTo(w * 0.56, h * 0.29)
      ..close();
    canvas.drawPath(rightOuter, whiteFill);
    canvas.drawPath(rightOuter, outline);

    final rightInner = Path()
      ..moveTo(w * 0.735, h * 0.37)
      ..quadraticBezierTo(w * 0.775, h * 0.25, w * 0.735, h * 0.195)
      ..lineTo(w * 0.63, h * 0.275)
      ..close();
    canvas.drawPath(rightInner, innerPaint);
  }

  void _drawFluffyHead(
    Canvas canvas,
    double w,
    double h,
    Paint whiteFill,
    Paint outline,
  ) {
    // Đầu mèo bo tròn với 2 chỏm lông má mềm mại không góc nhọn.
    final headPath = Path()
      ..moveTo(w * 0.50, h * 0.23)
      ..cubicTo(w * 0.67, h * 0.23, w * 0.76, h * 0.34, w * 0.765, h * 0.46)
      ..quadraticBezierTo(w * 0.805, h * 0.485, w * 0.775, h * 0.525)
      ..quadraticBezierTo(w * 0.80, h * 0.56, w * 0.76, h * 0.585)
      ..quadraticBezierTo(w * 0.72, h * 0.685, w * 0.50, h * 0.69)
      ..quadraticBezierTo(w * 0.28, h * 0.685, w * 0.24, h * 0.585)
      ..quadraticBezierTo(w * 0.20, h * 0.56, w * 0.225, h * 0.525)
      ..quadraticBezierTo(w * 0.195, h * 0.485, w * 0.235, h * 0.46)
      ..cubicTo(w * 0.24, h * 0.34, w * 0.33, h * 0.23, w * 0.50, h * 0.23)
      ..close();

    canvas.drawPath(headPath, whiteFill);
    canvas.drawPath(headPath, outline);
  }

  void _drawCheeks(Canvas canvas, double w, double h) {
    final cheekPaint = Paint()
      ..color = AppColors.softPink.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.30, h * 0.56),
        width: w * 0.082,
        height: h * 0.048,
      ),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.70, h * 0.56),
        width: w * 0.082,
        height: h * 0.048,
      ),
      cheekPaint,
    );
  }

  void _drawEyes(Canvas canvas, double w, double h, Paint outline) {
    final leftCenter = Offset(w * 0.39, h * 0.46);
    final rightCenter = Offset(w * 0.61, h * 0.46);

    if (expression == MascotExpression.password) {
      final squeezePaint = Paint()
        ..color = _mascotOutline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final leftX = Path()
        ..moveTo(leftCenter.dx - w * 0.055, leftCenter.dy - h * 0.04)
        ..lineTo(leftCenter.dx - w * 0.01, leftCenter.dy - h * 0.01)
        ..lineTo(leftCenter.dx - w * 0.055, leftCenter.dy + h * 0.015);
      canvas.drawPath(leftX, squeezePaint);

      final rightX = Path()
        ..moveTo(rightCenter.dx + w * 0.055, rightCenter.dy - h * 0.04)
        ..lineTo(rightCenter.dx + w * 0.01, rightCenter.dy - h * 0.01)
        ..lineTo(rightCenter.dx + w * 0.055, rightCenter.dy + h * 0.015);
      canvas.drawPath(rightX, squeezePaint);
      return;
    }

    if (expression == MascotExpression.success) {
      final arcPaint = Paint()
        ..color = AppColors.darkGreen
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round;

      for (final center in [leftCenter, rightCenter]) {
        final arc = Path()
          ..moveTo(center.dx - w * 0.045, center.dy + 2)
          ..quadraticBezierTo(
            center.dx,
            center.dy - h * 0.055,
            center.dx + w * 0.045,
            center.dy + 2,
          );
        canvas.drawPath(arc, arcPaint);
      }
      return;
    }

    if (blinkValue > 0.6) {
      for (final center in [leftCenter, rightCenter]) {
        canvas.drawLine(
          Offset(center.dx - w * 0.045, center.dy),
          Offset(center.dx + w * 0.045, center.dy),
          outline,
        );
      }
      return;
    }

    final eyeFill = Paint()
      ..color = AppColors.darkGreen
      ..style = PaintingStyle.fill;
    final catchlight = Paint()
      ..color = AppColors.white
      ..style = PaintingStyle.fill;

    if (expression == MascotExpression.greeting) {
      _drawShinyEye(canvas, leftCenter, w * 0.048, eyeFill, catchlight);
      final winkPath = Path()
        ..moveTo(rightCenter.dx - w * 0.045, rightCenter.dy)
        ..quadraticBezierTo(
          rightCenter.dx,
          rightCenter.dy - h * 0.042,
          rightCenter.dx + w * 0.045,
          rightCenter.dy,
        );
      canvas.drawPath(
        winkPath,
        Paint()
          ..color = AppColors.darkGreen
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    if (expression == MascotExpression.surprise) {
      final r = w * 0.054;
      for (final center in [leftCenter, rightCenter]) {
        canvas.drawCircle(center, r, Paint()..color = AppColors.white);
        canvas.drawCircle(center, r, outline);
        canvas.drawCircle(center, r * 0.56, eyeFill);
        canvas.drawCircle(
          center + Offset(-r * 0.22, -r * 0.22),
          r * 0.24,
          catchlight,
        );
      }
      return;
    }

    final pupilShift = Offset(lookX * w * 0.015, lookDown * h * 0.015);
    _drawShinyEye(
      canvas,
      leftCenter + pupilShift,
      w * 0.046,
      eyeFill,
      catchlight,
    );
    _drawShinyEye(
      canvas,
      rightCenter + pupilShift,
      w * 0.046,
      eyeFill,
      catchlight,
    );
  }

  void _drawShinyEye(
    Canvas canvas,
    Offset center,
    double radius,
    Paint eyeFill,
    Paint catchlight,
  ) {
    canvas.drawCircle(center, radius, eyeFill);
    canvas.drawCircle(
      center + Offset(-radius * 0.30, -radius * 0.30),
      radius * 0.34,
      catchlight,
    );
    canvas.drawCircle(
      center + Offset(radius * 0.26, radius * 0.26),
      radius * 0.14,
      catchlight,
    );
  }

  void _drawMouthAndNose(Canvas canvas, double w, double h, Paint outline) {
    final nose = Path()
      ..moveTo(w * 0.485, h * 0.515)
      ..lineTo(w * 0.515, h * 0.515)
      ..lineTo(w * 0.50, h * 0.538)
      ..close();
    canvas.drawPath(nose, Paint()..color = _mascotOutline);

    if (expression == MascotExpression.surprise) {
      final oRect = Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.595),
        width: w * 0.052,
        height: h * 0.062,
      );
      canvas.drawOval(oRect, Paint()..color = _mouthCoral);
      canvas.drawOval(oRect, outline);
      return;
    }

    if (expression == MascotExpression.looking) {
      if (mouthOpen > 0.15) {
        final depth = 0.035 + 0.05 * mouthOpen;
        final openMouth = Path()
          ..moveTo(w * 0.445, h * 0.56)
          ..quadraticBezierTo(w * 0.50, h * 0.575, w * 0.555, h * 0.56)
          ..quadraticBezierTo(
            w * 0.545,
            h * (0.565 + depth),
            w * 0.50,
            h * (0.565 + depth),
          )
          ..quadraticBezierTo(
            w * 0.455,
            h * (0.565 + depth),
            w * 0.445,
            h * 0.56,
          )
          ..close();
        canvas.drawPath(openMouth, Paint()..color = _mouthCoral);
        canvas.drawPath(openMouth, outline);
      } else {
        final wMouth = Path()
          ..moveTo(w * 0.455, h * 0.56)
          ..quadraticBezierTo(w * 0.478, h * 0.59, w * 0.50, h * 0.56)
          ..quadraticBezierTo(w * 0.522, h * 0.59, w * 0.545, h * 0.56);
        canvas.drawPath(wMouth, outline);
      }
      return;
    }

    if (expression == MascotExpression.peeking) {
      final smirk = Path()
        ..moveTo(w * 0.455, h * 0.565)
        ..quadraticBezierTo(w * 0.478, h * 0.595, w * 0.50, h * 0.565)
        ..quadraticBezierTo(w * 0.522, h * 0.595, w * 0.545, h * 0.565);
      canvas.drawPath(smirk, outline);
      return;
    }

    final openMouth = Path()
      ..moveTo(w * 0.445, h * 0.56)
      ..quadraticBezierTo(w * 0.50, h * 0.578, w * 0.555, h * 0.56)
      ..quadraticBezierTo(w * 0.545, h * 0.648, w * 0.50, h * 0.648)
      ..quadraticBezierTo(w * 0.455, h * 0.648, w * 0.445, h * 0.56)
      ..close();
    canvas.drawPath(openMouth, Paint()..color = _mouthCoral);
    canvas.drawPath(openMouth, outline);
  }

  void _drawDecorations(Canvas canvas, double w, double h) {
    final dashPaint = Paint()
      ..color = AppColors.primaryGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(w * 0.08, h * 0.25),
      Offset(w * 0.14, h * 0.30),
      dashPaint,
    );
    canvas.drawLine(
      Offset(w * 0.05, h * 0.37),
      Offset(w * 0.12, h * 0.38),
      dashPaint,
    );

    if (expression == MascotExpression.looking) {
      final qPainter = TextPainter(
        text: const TextSpan(
          text: '?',
          style: TextStyle(
            color: AppColors.primaryGreen,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      qPainter.paint(canvas, Offset(w * 0.85, h * 0.14));
    } else if (expression == MascotExpression.surprise) {
      final exPainter = TextPainter(
        text: const TextSpan(
          text: '!',
          style: TextStyle(
            color: _sparkGold,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      exPainter.paint(canvas, Offset(w * 0.86, h * 0.12));
    } else if (expression == MascotExpression.success) {
      final sparkPaint = Paint()
        ..color = _sparkGold
        ..style = PaintingStyle.fill;
      final shift = actionValue * 4.0;
      _drawFourPointStar(
        canvas,
        Offset(w * 0.11, h * 0.15 - shift),
        7,
        sparkPaint,
      );
      _drawFourPointStar(
        canvas,
        Offset(w * 0.89, h * 0.16 - shift),
        8,
        sparkPaint,
      );
      _drawFourPointStar(
        canvas,
        Offset(w * 0.83, h * 0.04 + shift),
        5,
        sparkPaint,
      );
    }
  }

  void _drawFourPointStar(Canvas canvas, Offset center, double r, Paint paint) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MascotHeadPainter oldDelegate) {
    return oldDelegate.expression != expression ||
        oldDelegate.lookX != lookX ||
        oldDelegate.lookDown != lookDown ||
        oldDelegate.mouthOpen != mouthOpen ||
        oldDelegate.blinkValue != blinkValue ||
        oldDelegate.actionValue != actionValue;
  }
}

/// Lớp vẽ mũ tốt nghiệp nằm gọn giữa hai tai mèo kèm tua mũ xanh nhạt đung đưa.
class _GraduationCapPainter extends CustomPainter {
  final double tasselSway;
  final double extraTilt;

  _GraduationCapPainter({required this.tasselSway, required this.extraTilt});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outline = Paint()
      ..color = _mascotOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    // Đặt mũ vừa vặn giữa 2 tai và nghiêng nhẹ tinh nghịch.
    canvas.translate(w * 0.51, h * 0.19);
    canvas.rotate(0.08 + extraTilt);

    // 1. Phần chóp tròn ôm sát đỉnh đầu mèo.
    final crownPath = Path()
      ..moveTo(-w * 0.115, h * 0.005)
      ..lineTo(w * 0.115, h * 0.005)
      ..lineTo(w * 0.105, h * 0.068)
      ..quadraticBezierTo(0, h * 0.095, -w * 0.105, h * 0.068)
      ..close();
    canvas.drawPath(crownPath, Paint()..color = _capDarkGreen);
    canvas.drawPath(crownPath, outline);

    // 2. Bảng vuông học thuật (mortarboard) dạng hình thoi cân đối.
    final topApex = Offset(0, -h * 0.115);
    final rightCorner = Offset(w * 0.19, -h * 0.03);
    final bottomCorner = Offset(0, h * 0.042);
    final leftCorner = Offset(-w * 0.19, -h * 0.03);

    final boardPath = Path()
      ..moveTo(topApex.dx, topApex.dy)
      ..lineTo(rightCorner.dx, rightCorner.dy)
      ..lineTo(bottomCorner.dx, bottomCorner.dy)
      ..lineTo(leftCorner.dx, leftCorner.dy)
      ..close();

    canvas.drawPath(boardPath, Paint()..color = _capTopGreen);
    canvas.drawPath(boardPath, outline);

    // Đường highlight nhẹ trên cạnh trên mũ.
    canvas.drawLine(
      Offset(-w * 0.14, -h * 0.035),
      Offset(0, -h * 0.092),
      Paint()
        ..color = AppColors.secondaryGreen.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // 3. Dây và tua mũ xanh lá nhạt rủ tự nhiên từ góc phải của mũ.
    final buttonPos = Offset(0, -h * 0.042);
    final rimDrop = Offset(w * 0.155, -h * 0.01);

    final cordPaint = Paint()
      ..color = AppColors.secondaryGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(buttonPos, rimDrop, outline);
    canvas.drawLine(buttonPos, rimDrop, cordPaint);

    // Nút nhỏ giữa đỉnh mũ.
    canvas.drawCircle(buttonPos, 2.8, Paint()..color = _capDarkGreen);

    // Tua mũ rủ xuống có đung đưa nhẹ.
    canvas.save();
    canvas.translate(rimDrop.dx, rimDrop.dy);
    canvas.rotate(-0.08 + tasselSway);

    final tasselTop = Offset(0, h * 0.095);
    canvas.drawLine(Offset.zero, tasselTop, outline);
    canvas.drawLine(Offset.zero, tasselTop, cordPaint);

    final tasselBody = Path()
      ..moveTo(-w * 0.018, h * 0.092)
      ..lineTo(w * 0.018, h * 0.092)
      ..lineTo(w * 0.038, h * 0.165)
      ..quadraticBezierTo(0, h * 0.182, -w * 0.038, h * 0.165)
      ..close();
    canvas.drawPath(tasselBody, Paint()..color = _innerEarMint);
    canvas.drawPath(tasselBody, outline);

    // Nút thắt nhỏ đầu chùm tua.
    canvas.drawCircle(
      Offset(0, h * 0.092),
      3.5,
      Paint()..color = AppColors.primaryGreen,
    );
    canvas.drawCircle(Offset(0, h * 0.092), 3.5, outline);

    // Vài nét tua mảnh.
    final fringePaint = Paint()
      ..color = _mascotOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(-w * 0.01, h * 0.125),
      Offset(-w * 0.016, h * 0.166),
      fringePaint,
    );
    canvas.drawLine(
      Offset(w * 0.01, h * 0.125),
      Offset(w * 0.016, h * 0.166),
      fringePaint,
    );

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GraduationCapPainter oldDelegate) {
    return oldDelegate.tasselSway != tasselSway ||
        oldDelegate.extraTilt != extraTilt;
  }
}

class _MascotForegroundPainter extends CustomPainter {
  final MascotExpression expression;
  final double cardTopOffset;
  final double coverProgress;
  final double arcSwing;
  final double peekProgress;
  final double actionValue;
  final double neckBounceY;

  _MascotForegroundPainter({
    required this.expression,
    required this.cardTopOffset,
    required this.coverProgress,
    required this.arcSwing,
    required this.peekProgress,
    required this.actionValue,
    required this.neckBounceY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outline = Paint()
      ..color = _mascotOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final whiteFill = Paint()
      ..color = AppColors.white
      ..style = PaintingStyle.fill;

    // 1. Yếm WS ôm sát cổ mèo (dịch chuyển cùng thân mèo, không dính vào mép dưới thẻ).
    canvas.save();
    canvas.translate(0, neckBounceY);
    _drawNeckBandana(canvas, w, h, outline);
    canvas.restore();

    // 2. Hai tay mèo (bám mép thẻ hoặc vươn lên che/hé mắt).
    _drawAnimatedArms(canvas, w, h, whiteFill, outline);
  }

  void _drawNeckBandana(Canvas canvas, double w, double h, Paint outline) {
    final bandanaPaint = Paint()
      ..color = AppColors.primaryGreen
      ..style = PaintingStyle.fill;

    // Đường cổ trên ôm ngay dưới cằm mèo (h * 0.65..0.69), mũi nhọn yếm nằm giữa 2 tay.
    final bandanaPath = Path()
      ..moveTo(w * 0.31, h * 0.66)
      ..quadraticBezierTo(w * 0.50, h * 0.715, w * 0.69, h * 0.66)
      ..quadraticBezierTo(w * 0.66, h * 0.77, w * 0.50, h * 0.835)
      ..quadraticBezierTo(w * 0.34, h * 0.77, w * 0.31, h * 0.66)
      ..close();

    canvas.drawPath(bandanaPath, bandanaPaint);
    canvas.drawPath(bandanaPath, outline);

    // Đường viền sáng nhẹ dọc cổ yếm.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.35, h * 0.69)
        ..quadraticBezierTo(w * 0.50, h * 0.735, w * 0.65, h * 0.69),
      Paint()
        ..color = AppColors.secondaryGreen.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    final wsPainter = TextPainter(
      text: TextSpan(
        text: 'WS',
        style: TextStyle(
          color: AppColors.white,
          fontSize: w * 0.068,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    wsPainter.paint(
      canvas,
      Offset(w * 0.50 - wsPainter.width / 2, h * 0.755 - wsPainter.height / 2),
    );
  }

  void _drawAnimatedArms(
    Canvas canvas,
    double w,
    double h,
    Paint whiteFill,
    Paint outline,
  ) {
    if (expression == MascotExpression.success) {
      final lift = Curves.easeInOut.transform(actionValue) * h * 0.055;
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, w, cardTopOffset));
      _drawSeamlessRaisedArm(
        canvas,
        shoulder: Offset(w * 0.25, cardTopOffset + 12),
        handCenter: Offset(w * 0.14, h * 0.42 - lift),
        angle: -0.42,
        w: w,
        h: h,
        whiteFill: whiteFill,
        outline: outline,
      );
      _drawSeamlessRaisedArm(
        canvas,
        shoulder: Offset(w * 0.75, cardTopOffset + 12),
        handCenter: Offset(w * 0.86, h * 0.42 - lift),
        angle: 0.42,
        w: w,
        h: h,
        whiteFill: whiteFill,
        outline: outline,
      );
      canvas.restore();
      return;
    }

    if (expression == MascotExpression.greeting && coverProgress < 0.05) {
      final wave = math.sin(actionValue * math.pi) * 0.28;
      _drawGrippingPaw(
        canvas,
        Offset(w * 0.28, h * 0.755),
        w,
        h,
        whiteFill,
        outline,
      );
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, w, cardTopOffset));
      _drawSeamlessRaisedArm(
        canvas,
        shoulder: Offset(w * 0.75, cardTopOffset + 12),
        handCenter: Offset(w * 0.86, h * 0.44),
        angle: -0.25 + wave,
        w: w,
        h: h,
        whiteFill: whiteFill,
        outline: outline,
      );
      canvas.restore();
      return;
    }

    if (coverProgress <= 0.01) {
      _drawGrippingPaw(
        canvas,
        Offset(w * 0.28, h * 0.755),
        w,
        h,
        whiteFill,
        outline,
      );
      _drawGrippingPaw(
        canvas,
        Offset(w * 0.72, h * 0.755),
        w,
        h,
        whiteFill,
        outline,
      );
      return;
    }

    final clipBottom =
        h - (h - cardTopOffset) * (coverProgress * 2.5).clamp(0.0, 1.0);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, clipBottom));

    final leftRest = Offset(w * 0.28, h * 0.75);
    final rightRest = Offset(w * 0.72, h * 0.75);

    final leftCover = Offset(w * 0.39, h * 0.465);
    final rightCover = Offset(w * 0.61, h * 0.465);

    final leftPeek = Offset(w * 0.34, h * 0.575);
    final rightPeek = rightCover;

    final leftTarget = Offset.lerp(leftCover, leftPeek, peekProgress)!;
    final rightTarget = Offset.lerp(rightCover, rightPeek, peekProgress)!;

    final leftHand =
        Offset.lerp(leftRest, leftTarget, coverProgress)! +
        Offset(-w * arcSwing, 0);
    final rightHand =
        Offset.lerp(rightRest, rightTarget, coverProgress)! +
        Offset(w * arcSwing, 0);

    _drawCleanArmAndMittenPaw(
      canvas,
      baseAnchor: Offset(w * 0.22, cardTopOffset + 16),
      handCenter: leftHand,
      isLeft: true,
      coverProgress: coverProgress,
      peekProgress: peekProgress,
      w: w,
      h: h,
      whiteFill: whiteFill,
      outline: outline,
    );

    _drawCleanArmAndMittenPaw(
      canvas,
      baseAnchor: Offset(w * 0.78, cardTopOffset + 16),
      handCenter: rightHand,
      isLeft: false,
      coverProgress: coverProgress,
      peekProgress: peekProgress,
      w: w,
      h: h,
      whiteFill: whiteFill,
      outline: outline,
    );

    canvas.restore();
  }

  void _drawGrippingPaw(
    Canvas canvas,
    Offset center,
    double w,
    double h,
    Paint whiteFill,
    Paint outline,
  ) {
    final pawW = w * 0.132;
    final pawH = h * 0.125;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: pawW, height: pawH),
      Radius.circular(pawW * 0.46),
    );
    canvas.drawRRect(rect, whiteFill);
    canvas.drawRRect(rect, outline);

    canvas.drawLine(
      Offset(center.dx - pawW * 0.16, center.dy + pawH * 0.18),
      Offset(center.dx - pawW * 0.16, center.dy + pawH * 0.44),
      outline,
    );
    canvas.drawLine(
      Offset(center.dx + pawW * 0.16, center.dy + pawH * 0.18),
      Offset(center.dx + pawW * 0.16, center.dy + pawH * 0.44),
      outline,
    );
  }

  void _drawSeamlessRaisedArm(
    Canvas canvas, {
    required Offset shoulder,
    required Offset handCenter,
    required double angle,
    required double w,
    required double h,
    required Paint whiteFill,
    required Paint outline,
  }) {
    final armOutline = Paint()
      ..color = _mascotOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.092 + 5.2
      ..strokeCap = StrokeCap.round;
    final armFill = Paint()
      ..color = AppColors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.092
      ..strokeCap = StrokeCap.round;

    final pawW = w * 0.135;
    final pawH = h * 0.13;

    canvas.drawLine(shoulder, handCenter, armOutline);
    _drawRotatedPawShape(
      canvas,
      handCenter,
      pawW + 5.0,
      pawH + 5.0,
      angle,
      Paint()..color = _mascotOutline,
    );

    canvas.drawLine(shoulder, handCenter, armFill);
    _drawRotatedPawShape(canvas, handCenter, pawW, pawH, angle, whiteFill);

    canvas.save();
    canvas.translate(handCenter.dx, handCenter.dy);
    canvas.rotate(angle);
    final padPaint = Paint()
      ..color = AppColors.softPink
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(0, pawH * 0.08), pawW * 0.18, padPaint);
    canvas.drawCircle(
      Offset(-pawW * 0.22, -pawH * 0.18),
      pawW * 0.09,
      padPaint,
    );
    canvas.drawCircle(Offset(0, -pawH * 0.24), pawW * 0.09, padPaint);
    canvas.drawCircle(Offset(pawW * 0.22, -pawH * 0.18), pawW * 0.09, padPaint);
    canvas.restore();
  }

  void _drawRotatedPawShape(
    Canvas canvas,
    Offset center,
    double pawW,
    double pawH,
    double angle,
    Paint paint,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: pawW, height: pawH),
        Radius.circular(pawW * 0.46),
      ),
      paint,
    );
    canvas.restore();
  }

  void _drawCleanArmAndMittenPaw(
    Canvas canvas, {
    required Offset baseAnchor,
    required Offset handCenter,
    required bool isLeft,
    required double coverProgress,
    required double peekProgress,
    required double w,
    required double h,
    required Paint whiteFill,
    required Paint outline,
  }) {
    final dir = isLeft ? 1.0 : -1.0;

    final elbow = Offset(
      (baseAnchor.dx + handCenter.dx) / 2 - dir * w * 0.045,
      (baseAnchor.dy + handCenter.dy) / 2,
    );
    final armPath = Path()
      ..moveTo(baseAnchor.dx, baseAnchor.dy)
      ..quadraticBezierTo(elbow.dx, elbow.dy, handCenter.dx, handCenter.dy);

    final armOutline = Paint()
      ..color = _mascotOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.094 + 5.2
      ..strokeCap = StrokeCap.round;
    final armFill = Paint()
      ..color = AppColors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.094
      ..strokeCap = StrokeCap.round;

    final pawAngle = isLeft
        ? dir * (0.42 - 0.18 * peekProgress) * coverProgress
        : dir * 0.42 * coverProgress;
    final pawW = w * 0.14;
    final pawH = h * 0.15;

    canvas.drawPath(armPath, armOutline);
    _drawRotatedPawShape(
      canvas,
      handCenter,
      pawW + 5.2,
      pawH + 5.2,
      pawAngle,
      Paint()..color = _mascotOutline,
    );

    canvas.drawPath(armPath, armFill);
    _drawRotatedPawShape(canvas, handCenter, pawW, pawH, pawAngle, whiteFill);

    canvas.save();
    canvas.translate(handCenter.dx, handCenter.dy);
    canvas.rotate(pawAngle);
    final toePaint = Paint()
      ..color = _mascotOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(-pawW * 0.17, -pawH * 0.44),
      Offset(-pawW * 0.17, -pawH * 0.24),
      toePaint,
    );
    canvas.drawLine(
      Offset(pawW * 0.17, -pawH * 0.44),
      Offset(pawW * 0.17, -pawH * 0.24),
      toePaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MascotForegroundPainter oldDelegate) {
    return oldDelegate.expression != expression ||
        oldDelegate.cardTopOffset != cardTopOffset ||
        oldDelegate.coverProgress != coverProgress ||
        oldDelegate.arcSwing != arcSwing ||
        oldDelegate.peekProgress != peekProgress ||
        oldDelegate.actionValue != actionValue ||
        oldDelegate.neckBounceY != neckBounceY;
  }
}
