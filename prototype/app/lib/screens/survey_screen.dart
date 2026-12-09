import 'package:flutter/material.dart';

import '../data/mock_repository.dart';
import 'home_screen.dart';

/// Màn hình khảo sát đầu vào (khung rỗng).
class SurveyScreen extends StatelessWidget {
  final MockRepository repository;

  const SurveyScreen({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Khảo sát đầu vào')),
      body: Center(
        child: FilledButton(
          onPressed: () {
            repository.markSurveyCompleted();
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => HomeScreen(repository: repository),
              ),
            );
          },
          child: const Text('Hoàn thành khảo sát'),
        ),
      ),
    );
  }
}
