import 'package:flutter/material.dart';

import '../data/mock_repository.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

/// Khung chính sau đăng nhập: thanh điều hướng Trang chủ / Lịch sử / Hồ sơ.
///
/// IndexedStack giữ cả 3 tab trong bộ nhớ nên đổi tab không phải tải lại.
class MainShell extends StatefulWidget {
  final MockRepository repository;

  const MainShell({super.key, required this.repository});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  /// Tăng mỗi khi về trang chủ sau một phiên, để các tab dựng lại với dữ liệu mới.
  int _refresh = 0;

  void _goHome() => setState(() {
    _tab = 0;
    _refresh++;
  });

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository;
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          HomeScreen(
            key: ValueKey('home$_refresh'),
            repository: repo,
            onSessionFinished: _goHome,
          ),
          HistoryScreen(
            key: ValueKey('history$_refresh'),
            repository: repo,
            onStartPractice: () => setState(() => _tab = 0),
          ),
          ProfileScreen(key: ValueKey('profile$_refresh'), repository: repo),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Trang chủ',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'Lịch sử'),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Hồ sơ',
          ),
        ],
      ),
    );
  }
}
