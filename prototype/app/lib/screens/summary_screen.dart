import 'package:flutter/material.dart';

import '../data/mock_repository.dart';

/// Màn hình tổng kết phiên hội thoại (khung rỗng).
class SummaryScreen extends StatelessWidget {
  final MockRepository repository;

  const SummaryScreen({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tổng kết')),
      body: Center(
        child: FilledButton(
          onPressed: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
          child: const Text('Về trang chủ'),
        ),
      ),
    );
  }
}
