import 'package:flutter/material.dart';

import '../data/mock_repository.dart';
import 'conversation_screen.dart';

/// Màn hình chi tiết tình huống (khung rỗng).
class ScenarioDetailScreen extends StatelessWidget {
  final MockRepository repository;

  const ScenarioDetailScreen({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết tình huống')),
      body: Center(
        child: FilledButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ConversationScreen(repository: repository),
              ),
            );
          },
          child: const Text('Bắt đầu'),
        ),
      ),
    );
  }
}
