import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/mock_repository.dart';
import '../../../models/auth_session.dart';
import '../../../screens/home_screen.dart';
import '../../../screens/survey_screen.dart';
import '../animations/mascot_animation.dart';
import '../widgets/auth_scaffold.dart';
import 'login_screen.dart';

/// Màn chào mừng khi mở app mà đã có phiên đăng nhập (UR-27).
class WelcomeScreen extends StatelessWidget {
  final MockRepository repository;
  final AuthSession session;

  const WelcomeScreen({
    super.key,
    required this.repository,
    required this.session,
  });

  void _continue(BuildContext context) {
    // Chưa làm khảo sát đầu vào thì đi tới khảo sát thay vì trang chủ.
    final Widget next = session.surveyCompleted
        ? HomeScreen(repository: repository)
        : SurveyScreen(repository: repository);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => next),
    );
  }

  void _logout(BuildContext context) {
    repository.clearSession();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => LoginScreen(repository: repository)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AuthScaffold(
      expression: MascotExpression.greeting,
      lookProgress: 0,
      typingEnergy: 0,
      onMascotTap: () {},
      card: AuthCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Chào mừng trở lại,',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              session.displayName,
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 27,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              session.surveyCompleted
                  ? 'Sẵn sàng luyện nói hôm nay chưa?'
                  : 'Trả lời vài câu hỏi ngắn để WeeSay gợi ý bài phù hợp.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () => _continue(context),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: Text(
                  session.surveyCompleted
                      ? 'Vào trang chủ'
                      : 'Làm khảo sát đầu vào',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => _logout(context),
              child: const Text('Không phải bạn? Đăng xuất'),
            ),
          ],
        ),
      ),
    );
  }
}
