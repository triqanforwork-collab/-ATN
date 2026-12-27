import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/mock_repository.dart';
import '../../../models/auth_session.dart';
import '../../../screens/main_shell.dart';
import '../../../screens/survey_screen.dart';
import '../animations/mascot_animation.dart';
import '../widgets/auth_scaffold.dart';
import 'login_screen.dart';

/// Màn đầu tiên sau khi đăng nhập: chưa làm khảo sát đầu vào thì đi tới khảo
/// sát thay vì trang chủ (FR-AUTH-10).
Widget homeOrSurvey(MockRepository repository) =>
    repository.savedSession?.surveyCompleted ?? false
    ? MainShell(repository: repository)
    : SurveyScreen(repository: repository);

/// Lưu phiên để lần mở app sau hiện màn chào mừng (UR-27), chờ linh vật ăn mừng
/// xong rồi vào app, bỏ hết các màn xác thực phía sau.
Future<void> enterApp(
  BuildContext context,
  MockRepository repository,
  AuthSession session,
) async {
  await repository.saveSession(session);
  await Future<void>.delayed(const Duration(milliseconds: 850));
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => homeOrSurvey(repository)),
    (_) => false,
  );
}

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
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => homeOrSurvey(repository)),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final nav = Navigator.of(context);
    await repository.logout();
    nav.pushReplacement(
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
