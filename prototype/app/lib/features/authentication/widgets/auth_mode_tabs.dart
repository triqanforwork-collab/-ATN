import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import 'custom_text_field.dart';

/// Phương thức định danh người dùng trong luồng xác thực.
enum AuthIdentityMode { email, phone }

/// Chuẩn hóa số điện thoại Việt Nam để hiển thị (+84 ...).
String formatVietnamPhone(String rawPhone) {
  final trimmed = rawPhone.trim();
  if (trimmed.isEmpty) return '';
  // shortcut: hardcode +84, nâng cấp lên chọn mã quốc gia khi mở rộng đa thị trường.
  final normalized = trimmed.startsWith('0') ? trimmed.substring(1) : trimmed;
  return '+84 $normalized';
}

/// Định danh gửi lên máy chủ: email, hoặc số điện thoại dạng +84987654321.
String authIdentifier(
  AuthIdentityMode mode,
  TextEditingController email,
  TextEditingController phone,
) => mode == AuthIdentityMode.email
    ? email.text.trim()
    : formatVietnamPhone(phone.text).replaceAll(' ', '');

/// Báo lỗi máy chủ trả về, dùng chung cho các màn xác thực.
void showAuthError(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.errorRed,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
      ),
    );
}

/// Kiểm tra tên dùng chung cho màn đăng ký và màn hỏi tên sau khi vào bằng Google.
String? validateAuthName(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Hãy nhập tên của bạn.';
  return text.length < 2 ? 'Tên cần ít nhất 2 ký tự.' : null;
}

/// Kiểm tra hợp lệ Email dùng chung cho Login, Register và Forgot Password.
String? validateAuthEmail(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) {
    return 'Hãy nhập địa chỉ email.';
  }
  // Cùng luật với máy chủ (backend/app/account.py).
  if (!RegExp(
    r'^[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)+$',
    caseSensitive: false,
  ).hasMatch(text)) {
    return 'Email chưa đúng định dạng.';
  }
  return null;
}

/// Kiểm tra hợp lệ Số điện thoại (9-11 chữ số sau +84).
String? validateAuthPhone(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) {
    return 'Hãy nhập số điện thoại.';
  }
  if (!RegExp(r'^0?[1-9][0-9]{8,10}$').hasMatch(text)) {
    return 'Số điện thoại cần có 9–11 chữ số.';
  }
  return null;
}

/// Thanh chuyển đổi giữa phương thức Email và Số điện thoại dùng chung cho các thẻ Auth.
class AuthModeTabs extends StatelessWidget {
  final AuthIdentityMode selectedMode;
  final ValueChanged<AuthIdentityMode> onModeChanged;
  final bool enabled;

  const AuthModeTabs({
    super.key,
    required this.selectedMode,
    required this.onModeChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTabItem(
              key: const ValueKey('auth_mode_tab_email'),
              label: 'Email',
              icon: Icons.mail_outline_rounded,
              selected: selectedMode == AuthIdentityMode.email,
              enabled: enabled,
              onTap: () => onModeChanged(AuthIdentityMode.email),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeTabItem(
              key: const ValueKey('auth_mode_tab_phone'),
              label: 'Điện thoại',
              icon: Icons.phone_outlined,
              selected: selectedMode == AuthIdentityMode.phone,
              enabled: enabled,
              onTap: () => onModeChanged(AuthIdentityMode.phone),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTabItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _ModeTabItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fgColor = selected ? AppColors.white : AppColors.textMuted;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: enabled && !selected ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: fgColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ô nhập Email hoặc Số điện thoại chuyển đổi mượt theo tab đang chọn.
class AuthIdentityField extends StatelessWidget {
  final AuthIdentityMode mode;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final FocusNode emailFocusNode;
  final FocusNode phoneFocusNode;
  final bool enabled;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onFieldSubmitted;

  const AuthIdentityField({
    super.key,
    required this.mode,
    required this.emailController,
    required this.phoneController,
    required this.emailFocusNode,
    required this.phoneFocusNode,
    this.enabled = true,
    this.textInputAction = TextInputAction.next,
    this.onFieldSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: mode == AuthIdentityMode.email
          ? WeeSayTextField(
              key: const ValueKey('identity_field_email'),
              controller: emailController,
              focusNode: emailFocusNode,
              hintText: 'Địa chỉ email',
              prefixIcon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: textInputAction,
              autofillHints: const [AutofillHints.email],
              enabled: enabled,
              onFieldSubmitted: onFieldSubmitted,
              validator: validateAuthEmail,
            )
          : WeeSayTextField(
              key: const ValueKey('identity_field_phone'),
              controller: phoneController,
              focusNode: phoneFocusNode,
              hintText: 'Số điện thoại',
              prefixIcon: Icons.phone_outlined,
              // shortcut: hardcode +84, nâng cấp khi hỗ trợ nhiều quốc gia.
              prefixText: '+84 ',
              keyboardType: TextInputType.phone,
              textInputAction: textInputAction,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              enabled: enabled,
              onFieldSubmitted: onFieldSubmitted,
              validator: validateAuthPhone,
            ),
    );
  }
}
