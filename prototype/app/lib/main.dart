import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'data/mock_repository.dart';
import 'features/authentication/screens/login_screen.dart';

void main() {
  runApp(SpeakingPracticeApp(repository: MockRepository()));
}

/// Root widget của ứng dụng WeeSay.
class SpeakingPracticeApp extends StatelessWidget {
  final MockRepository repository;

  const SpeakingPracticeApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WeeSay',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: LoginScreen(repository: repository),
    );
  }
}
