import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'data/mock_repository.dart';
import 'features/authentication/screens/login_screen.dart';
import 'features/authentication/screens/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = MockRepository();
  await repository.restoreSession();
  runApp(SpeakingPracticeApp(repository: repository));
}

/// Root widget của ứng dụng WeeSay.
class SpeakingPracticeApp extends StatelessWidget {
  final MockRepository repository;

  const SpeakingPracticeApp({super.key, required this.repository});

  /// Có phiên đã lưu thì vào màn chào mừng, chưa có thì vào màn đăng nhập.
  Widget _startScreen() {
    final session = repository.savedSession;
    if (session == null) {
      return LoginScreen(repository: repository);
    }
    return WelcomeScreen(repository: repository, session: session);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WeeSay',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: _startScreen(),
    );
  }
}
