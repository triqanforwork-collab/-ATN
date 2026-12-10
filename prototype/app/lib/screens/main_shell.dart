import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

import '../data/mock_repository.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'learning_path_screen.dart';
import 'profile_screen.dart';

/// Khung chính sau đăng nhập: thanh điều hướng Trang chủ / Lộ trình /
/// Lịch sử / Hồ sơ.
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
      // TickerMode tắt animation ở tab đang ẩn; bật lại khi chọn tab, linh vật
      // trong thẻ chính nghe tín hiệu này để vẫy tay một lần.
      body: IndexedStack(
        index: _tab,
        children: [
          for (final (i, page) in <Widget>[
            HomeScreen(
              key: ValueKey('home$_refresh'),
              repository: repo,
              onSessionFinished: _goHome,
            ),
            LearningPathScreen(
              key: ValueKey('path$_refresh'),
              repository: repo,
            ),
            HistoryScreen(
              key: ValueKey('history$_refresh-$_tab'),
              repository: repo,
              onStartPractice: () => setState(() => _tab = 0),
            ),
            ProfileScreen(
              key: ValueKey('profile$_refresh-$_tab'),
              repository: repo,
            ),
          ].indexed)
            TickerMode(enabled: i == _tab, child: page),
        ],
      ),
      // Thanh điều hướng nổi: viên bo tròn cách mép dưới, có bóng nhẹ.
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: AppColors.cardShadow,
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: NavigationBar(
            height: 64,
            backgroundColor: Colors.transparent,
            indicatorColor: AppColors.lightMint,
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.mic_none_rounded),
                selectedIcon: Icon(
                  Icons.mic_rounded,
                  color: AppColors.primaryGreen,
                ),
                label: 'Luyện nói',
              ),
              NavigationDestination(
                icon: Icon(Icons.lightbulb_outline_rounded),
                selectedIcon: Icon(
                  Icons.lightbulb_rounded,
                  color: AppColors.primaryGreen,
                ),
                label: 'Củng cố',
              ),
              NavigationDestination(
                icon: Icon(Icons.history),
                selectedIcon: Icon(
                  Icons.history,
                  color: AppColors.primaryGreen,
                ),
                label: 'Lịch sử',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person, color: AppColors.primaryGreen),
                label: 'Hồ sơ',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
