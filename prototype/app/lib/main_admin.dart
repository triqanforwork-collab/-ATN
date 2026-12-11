import 'package:flutter/material.dart';

import 'admin/admin_data.dart';
import 'admin/admin_shell.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/mock_repository.dart';

/// Điểm vào của web quản trị WeeSay: cùng mã nguồn với app người học
/// (dùng chung theme, model, MockRepository), build riêng:
///   flutter build web -t lib/main_admin.dart -o build/admin_web
void main() {
  runApp(AdminApp(store: AdminStore(MockRepository())));
}

class AdminApp extends StatelessWidget {
  final AdminStore store;
  const AdminApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final base = AppTheme.lightTheme;
    // Trên màn rộng nút không kéo hết chiều ngang như trên điện thoại.
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return MaterialApp(
      title: 'WeeSay – Quản trị',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryGreen,
            foregroundColor: AppColors.white,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            shape: shape,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.darkGreen,
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            side: const BorderSide(color: AppColors.border, width: 1.4),
            shape: shape,
          ),
        ),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      ),
      home: AdminLoginScreen(store: store),
    );
  }
}
