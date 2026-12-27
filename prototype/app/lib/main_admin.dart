import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'admin/admin_api.dart';
import 'admin/admin_shell.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';

/// Điểm vào của web quản trị WeeSay: cùng mã nguồn với app người học
/// (dùng chung theme, model, lớp gọi máy chủ), build riêng:
///   flutter build web -t lib/main_admin.dart -o build/admin_web
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = AdminApi();
  await api.restore();
  runApp(AdminApp(api: api));
}

class AdminApp extends StatefulWidget {
  final AdminApi api;
  const AdminApp({super.key, required this.api});

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    widget.api.addListener(_closeDialogs);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    widget.api.removeListener(_closeDialogs);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  void _onPointer(PointerEvent _) => widget.api.keepAlive();

  bool _onKey(KeyEvent _) {
    widget.api.keepAlive();
    return false; // chỉ nghe, phím vẫn tới ô đang gõ
  }

  /// Hết phiên giữa lúc đang mở hộp thoại: đóng lại để thấy màn đăng nhập.
  void _closeDialogs() {
    if (!widget.api.signedIn) {
      _navigator.currentState?.popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = AppTheme.lightTheme;
    // Trên màn rộng nút không kéo hết chiều ngang như trên điện thoại.
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return MaterialApp(
      title: 'WeeSay – Quản trị',
      navigatorKey: _navigator,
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
      home: ListenableBuilder(
        listenable: widget.api,
        builder: (context, _) => widget.api.signedIn
            ? AdminShell(api: widget.api)
            : AdminLoginScreen(api: widget.api),
      ),
    );
  }
}
