import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../animations/mascot_animation.dart';
import 'mascot_widget.dart';

/// Tính toán vị trí con trỏ [-1.0, 1.0] và năng lượng mở miệng [0.0, 1.0] từ ô nhập liệu.
({double lookProgress, double typingEnergy}) computeMascotLookMetrics(
  TextEditingController controller,
) {
  final text = controller.text;
  final selection = controller.selection;
  final caretIndex =
      selection.baseOffset >= 0 ? selection.baseOffset : text.length;
  final normalized = ((caretIndex / 24.0) * 2.0 - 1.0).clamp(-1.0, 1.0);
  final energy = (text.length / 8.0).clamp(0.0, 1.0);
  return (lookProgress: normalized, typingEnergy: energy);
}

/// Khung nền và bố cục dùng chung cho màn Đăng nhập & Đăng ký của WeeSay.
class AuthScaffold extends StatelessWidget {
  final MascotExpression expression;
  final double lookProgress;
  final double typingEnergy;
  final VoidCallback onMascotTap;
  final Widget card;

  const AuthScaffold({
    super.key,
    required this.expression,
    required this.lookProgress,
    required this.typingEnergy,
    required this.onMascotTap,
    required this.card,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const _OrganicMintBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const double mascotWidth = 230;
                const double cardTopOffset =
                    mascotWidth * kMascotAspectRatio * 0.76;

                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 28,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const _WeeSayBrandHeader(),
                            const SizedBox(height: 6),
                            Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.topCenter,
                              children: [
                                Positioned(
                                  top: 18,
                                  child: CustomPaint(
                                    size: const Size(330, 220),
                                    painter: _MascotAuraPainter(),
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  child: WeeSayMascotHead(
                                    expression: expression,
                                    lookProgress: lookProgress,
                                    emailTypingEnergy: typingEnergy,
                                    width: mascotWidth,
                                    onTap: onMascotTap,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: cardTopOffset,
                                  ),
                                  child: card,
                                ),
                                Positioned(
                                  top: 0,
                                  child: WeeSayMascotForeground(
                                    expression: expression,
                                    width: mascotWidth,
                                    cardTopOffset: cardTopOffset,
                                    onTap: onMascotTap,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Thẻ trắng bo tròn kèm bóng đổ xanh nhạt dùng chung cho Login & Register.
class AuthCard extends StatelessWidget {
  final Widget child;

  const AuthCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 34, 22, 22),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.9),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryGreen.withValues(alpha: 0.14),
            blurRadius: 32,
            spreadRadius: 2,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _WeeSayBrandHeader extends StatelessWidget {
  const _WeeSayBrandHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.primaryGreen,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'WS',
            style: TextStyle(
              color: AppColors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Text(
          'WeeSay',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }
}

class _MascotAuraPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final mintPaint = Paint()
      ..color = AppColors.lightMint
      ..style = PaintingStyle.fill;

    final blob = Path()
      ..moveTo(w * 0.20, h * 0.45)
      ..cubicTo(w * 0.14, h * 0.12, w * 0.46, h * 0.02, w * 0.65, h * 0.14)
      ..cubicTo(w * 0.88, h * 0.18, w * 0.90, h * 0.56, w * 0.78, h * 0.76)
      ..cubicTo(w * 0.60, h * 0.92, w * 0.24, h * 0.86, w * 0.20, h * 0.45)
      ..close();
    canvas.drawPath(blob, mintPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OrganicMintBackground extends StatelessWidget {
  const _OrganicMintBackground();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -90,
            right: -70,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                color: AppColors.lightMint.withValues(alpha: 0.85),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            top: 160,
            left: -80,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                color: AppColors.lightMint.withValues(alpha: 0.9),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -50,
            child: Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                color: AppColors.lightMint.withValues(alpha: 0.85),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
