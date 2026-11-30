import 'package:flutter/material.dart';

import '../data/mock_repository.dart';
import 'summary_screen.dart';

/// Màn hình hội thoại (khung rỗng).
class ConversationScreen extends StatelessWidget {
  final MockRepository repository;

  const ConversationScreen({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hội thoại')),
      body: Center(
        child: FilledButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SummaryScreen(repository: repository),
              ),
            );
          },
          child: const Text('Kết thúc'),
        ),
      ),
    );
  }
}
