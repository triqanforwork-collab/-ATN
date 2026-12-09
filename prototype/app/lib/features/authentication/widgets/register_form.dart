import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'auth_mode_tabs.dart';
import 'auth_scaffold.dart';
import 'custom_text_field.dart';
import 'social_login_button.dart';

/// Thẻ form đăng ký tài khoản hỗ trợ Email hoặc Số điện thoại theo đồng bộ WeeSay.
class RegisterForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final AuthIdentityMode authMode;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final FocusNode nameFocusNode;
  final FocusNode emailFocusNode;
  final FocusNode phoneFocusNode;
  final FocusNode passwordFocusNode;
  final FocusNode confirmPasswordFocusNode;
  final bool obscurePassword;
  final bool obscureConfirmPassword;
  final bool isLoading;
  final ValueChanged<AuthIdentityMode> onAuthModeChanged;
  final VoidCallback onTogglePasswordVisibility;
  final VoidCallback onToggleConfirmPasswordVisibility;
  final VoidCallback onRegister;
  final VoidCallback onGoogleSignUp;
  final VoidCallback onBackToLogin;

  const RegisterForm({
    super.key,
    required this.formKey,
    required this.authMode,
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.nameFocusNode,
    required this.emailFocusNode,
    required this.phoneFocusNode,
    required this.passwordFocusNode,
    required this.confirmPasswordFocusNode,
    required this.obscurePassword,
    required this.obscureConfirmPassword,
    required this.isLoading,
    required this.onAuthModeChanged,
    required this.onTogglePasswordVisibility,
    required this.onToggleConfirmPasswordVisibility,
    required this.onRegister,
    required this.onGoogleSignUp,
    required this.onBackToLogin,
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
              'Create account',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 27,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Start your English journey.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(fontSize: 15),
            ),
            const SizedBox(height: 18),
            AuthModeTabs(
              selectedMode: authMode,
              onModeChanged: onAuthModeChanged,
              enabled: !isLoading,
            ),
            const SizedBox(height: 16),
            WeeSayTextField(
              controller: nameController,
              focusNode: nameFocusNode,
              hintText: 'Full name',
              prefixIcon: Icons.person_outline_rounded,
              keyboardType: TextInputType.name,
              textInputAction: TextInputAction.next,
              enabled: !isLoading,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) {
                  return 'Please enter your full name.';
                }
                if (text.length < 2) {
                  return 'Name should be at least 2 characters.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            AuthIdentityField(
              mode: authMode,
              emailController: emailController,
              phoneController: phoneController,
              emailFocusNode: emailFocusNode,
              phoneFocusNode: phoneFocusNode,
              enabled: !isLoading,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            WeeSayTextField(
              controller: passwordController,
              focusNode: passwordFocusNode,
              hintText: 'Password',
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: obscurePassword,
              textInputAction: TextInputAction.next,
              enabled: !isLoading,
              suffixIcon: IconButton(
                onPressed: isLoading ? null : onTogglePasswordVisibility,
                tooltip: obscurePassword ? 'Show password' : 'Hide password',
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
                  return 'Please enter a password.';
                }
                if ((value ?? '').length < 6) {
                  return 'Password should be at least 6 characters.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            WeeSayTextField(
              controller: confirmPasswordController,
              focusNode: confirmPasswordFocusNode,
              hintText: 'Confirm password',
              prefixIcon: Icons.lock_outline_rounded,
              obscureText: obscureConfirmPassword,
              textInputAction: TextInputAction.done,
              enabled: !isLoading,
              onFieldSubmitted: (_) => onRegister(),
              suffixIcon: IconButton(
                onPressed: isLoading ? null : onToggleConfirmPasswordVisibility,
                tooltip: obscureConfirmPassword
                    ? 'Show confirm password'
                    : 'Hide confirm password',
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
                  return 'Please confirm your password.';
                }
                if (value != passwordController.text) {
                  return 'Passwords do not match.';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: isLoading ? null : onRegister,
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
                        'Register',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(child: Divider(color: AppColors.border)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'or',
                    style: textTheme.bodyMedium?.copyWith(fontSize: 13),
                  ),
                ),
                const Expanded(child: Divider(color: AppColors.border)),
              ],
            ),
            const SizedBox(height: 16),
            SocialLoginButton(
              isLoading: isLoading,
              onPressed: onGoogleSignUp,
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Already have an account?',
                  style: textTheme.bodyMedium?.copyWith(fontSize: 14),
                ),
                TextButton(
                  onPressed: isLoading ? null : onBackToLogin,
                  child: const Text('Log In'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
