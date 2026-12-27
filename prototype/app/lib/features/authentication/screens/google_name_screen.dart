import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/auth_api.dart';
import '../../../data/mock_repository.dart';
import '../../../models/auth_session.dart';
import '../animations/mascot_animation.dart';
import '../widgets/age_confirm_field.dart';
import '../widgets/auth_mode_tabs.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/custom_text_field.dart';
import 'welcome_screen.dart';

/// Việc của nút "Tiếp tục với Google" ở màn đăng nhập và màn đăng ký. Đã có tài
/// khoản thì trả về phiên; người mới thì mở [GoogleNameScreen], màn đó tự vào
/// ứng dụng nên ở đây trả null như khi bấm hủy.
Future<AuthSession?> continueWithGoogle(
  BuildContext context,
  MockRepository repository,
) async {
  final google = await repository.api.loginWithGoogle();
  if (google != null && google.session == null && context.mounted) {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => GoogleNameScreen(
          repository: repository,
          idToken: google.idToken,
          suggestedName: google.suggestedName,
        ),
      ),
    );
  }
  return google?.session;
}

/// Hỏi tên hiển thị và xác nhận độ tuổi, chỉ hiện ở lần đầu vào bằng Google
/// (FR-AUTH-05, 13). Bấm Tiếp tục thì máy chủ mới tạo tài khoản, nên hủy hay
/// thoát giữa chừng đều không để lại dữ liệu.
class GoogleNameScreen extends StatefulWidget {
  final MockRepository repository;
  final String idToken;
  final String suggestedName;

  const GoogleNameScreen({
    super.key,
    required this.repository,
    required this.idToken,
    required this.suggestedName,
  });

  @override
  State<GoogleNameScreen> createState() => _GoogleNameScreenState();
}

class _GoogleNameScreenState extends State<GoogleNameScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.suggestedName);
  final _nameFocus = FocusNode();
  bool _isLoading = false;
  bool _done = false;

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    final AuthSession session;
    try {
      session = await widget.repository.api.registerWithGoogle(
        widget.idToken,
        _name.text.trim(),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthError(context, e.message);
      // Mã của Google chỉ sống một giờ, để lâu hơn thì phải bấm nút Google lại.
      if (e.code == 'google_failed') return Navigator.of(context).pop();
      setState(() => _isLoading = false);
      return;
    }
    if (!mounted) return;
    setState(() => _done = true);
    await enterApp(context, widget.repository, session);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final card = AuthCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Gọi bạn là gì nhỉ?',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 27,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Chọn tên hiển thị trong WeeSay.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 18),
            WeeSayTextField(
              controller: _name,
              focusNode: _nameFocus,
              hintText: 'Tên hiển thị',
              prefixIcon: Icons.person_outline_rounded,
              keyboardType: TextInputType.name,
              textInputAction: TextInputAction.done,
              enabled: !_isLoading,
              validator: validateAuthName,
            ),
            const SizedBox(height: 8),
            AgeConfirmField(enabled: !_isLoading),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _isLoading ? null : _create,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.white,
                        ),
                      )
                    : const Text(
                        'Tiếp tục',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
              child: const Text('Hủy đăng ký'),
            ),
          ],
        ),
      ),
    );

    // Linh vật nhìn theo con trỏ khi đang gõ tên, giống hai màn kia.
    return ListenableBuilder(
      listenable: Listenable.merge([_name, _nameFocus]),
      builder: (_, _) {
        final look = computeMascotLookMetrics(_name);
        return AuthScaffold(
          expression: _done
              ? MascotExpression.success
              : _nameFocus.hasFocus
              ? MascotExpression.looking
              : MascotExpression.greeting,
          lookProgress: look.lookProgress,
          typingEnergy: look.typingEnergy,
          onMascotTap: () {},
          card: card,
        );
      },
    );
  }
}
