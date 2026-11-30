import 'package:flutter/material.dart';

import '../data/mock_repository.dart';
import 'scenario_detail_screen.dart';

/// Màn hình trang chủ (khung rỗng).
class HomeScreen extends StatelessWidget {
  final MockRepository repository;

  const HomeScreen({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trang chủ')),
      body: Center(
        child: FilledButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ScenarioDetailScreen(repository: repository),
              ),
            );
          },
          child: const Text('Chọn tình huống'),
        ),
      ),
    );
  }
}
