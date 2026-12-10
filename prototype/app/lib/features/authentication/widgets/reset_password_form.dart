import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'auth_scaffold.dart';
import 'custom_text_field.dart';

/// Thẻ form đặt lại mật khẩu mới sau khi xác thực thành công mã OTP 6 số.
class ResetPasswordForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String email;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final FocusNode passwordFocusNode;
  final FocusNode confirmPasswordFocusNode;
  final bool obscurePassword;
  final bool obscureConfirmPassword;
  final bool isLoading;
  final VoidCallback onTogglePasswordVisibility;
  final VoidCallback onToggleConfirmPasswordVisibility;
  final VoidCallback onSubmit;

  const ResetPasswordForm({
    super.key,
    required this.formKey,
    required this.email,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.passwordFocusNode,
    required this.confirmPasswordFocusNode,
    required this.obscurePassword,
    required this.obscureConfirmPassword,
    required this.isLoading,
    required this.onTogglePasswordVisibility,
    required this.onToggleConfirmPasswordVisibility,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AuthCard(
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tạo mật khẩu mới',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Đặt mật khẩu mới cho $email',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 22),
            WeeSayTextField(
              controller: passwordController,
              focusNode: passwordFocusNode,
              hintText: 'Mật khẩu mới',
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: obscurePassword,
              textInputAction: TextInputAction.next,
              enabled: !isLoading,
              suffixIcon: IconButton(
                onPressed: isLoading ? null : onTogglePasswordVisibility,
                tooltip: obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                icon: Icon(
                  obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.textMuted,
                  size: 20,
                ),
              ),
              validator: (value) {
                if ((value ?? '').isEmpty) {
                  return 'Hãy nhập mật khẩu mới.';
                }
                if ((value ?? '').length < 6) {
                  return 'Mật khẩu cần ít nhất 6 ký tự.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            WeeSayTextField(
              controller: confirmPasswordController,
              focusNode: confirmPasswordFocusNode,
              hintText: 'Nhập lại mật khẩu mới',
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: obscureConfirmPassword,
              textInputAction: TextInputAction.done,
              enabled: !isLoading,
              onFieldSubmitted: (_) => onSubmit(),
              suffixIcon: IconButton(
                onPressed: isLoading ? null : onToggleConfirmPasswordVisibility,
                tooltip: obscureConfirmPassword
                    ? 'Hiện mật khẩu nhập lại'
                    : 'Ẩn mật khẩu nhập lại',
                icon: Icon(
                  obscureConfirmPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.textMuted,
                  size: 20,
                ),
              ),
              validator: (value) {
                if ((value ?? '').isEmpty) {
                  return 'Hãy nhập lại mật khẩu mới.';
                }
                if (value != passwordController.text) {
                  return 'Mật khẩu nhập lại không khớp.';
                }
                return null;
              },
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: isLoading ? null : onSubmit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryGreen,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.white,
                        ),
                      )
                    : const Text(
                        'Đặt lại mật khẩu',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
