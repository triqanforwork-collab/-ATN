import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/auth_api.dart';
import '../../../data/mock_repository.dart';
import '../animations/mascot_animation.dart';
import '../widgets/auth_mode_tabs.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/reset_password_form.dart';

/// Màn hình đổi mật khẩu mới sau khi xác thực OTP thành công.
class ResetPasswordScreen extends StatefulWidget {
  final MockRepository repository;
  final String email;

  /// Mã đặt lại mật khẩu, máy chủ cấp khi OTP đúng, dùng được 10 phút.
  final String resetToken;

  const ResetPasswordScreen({
    super.key,
    required this.repository,
    required this.email,
    required this.resetToken,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();

  MascotExpression _expression = MascotExpression.greeting;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  Timer? _transientExpressionTimer;

  @override
  void initState() {
    super.initState();

    _passwordFocusNode.addListener(_handleFocusChange);
    _confirmPasswordFocusNode.addListener(_handleFocusChange);

    _transientExpressionTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      if (_expression == MascotExpression.greeting) {
        _handleFocusChange();
      }
    });
  }

  @override
  void dispose() {
    _transientExpressionTimer?.cancel();
    _passwordFocusNode.removeListener(_handleFocusChange);
    _confirmPasswordFocusNode.removeListener(_handleFocusChange);
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (_isLoading || _expression == MascotExpression.success) return;

    final MascotExpression next;
    if (_passwordFocusNode.hasFocus) {
      next = _obscurePassword
          ? MascotExpression.password
          : MascotExpression.peeking;
    } else if (_confirmPasswordFocusNode.hasFocus) {
      next = _obscureConfirmPassword
          ? MascotExpression.password
          : MascotExpression.peeking;
    } else {
      next = MascotExpression.idle;
    }

    if (next != _expression) {
      setState(() => _expression = next);
    }
  }

  void _togglePasswordVisibility() {
    setState(() => _obscurePassword = !_obscurePassword);
    if (!_passwordFocusNode.hasFocus) {
      _passwordFocusNode.requestFocus();
    }
    _handleFocusChange();
  }

  void _toggleConfirmPasswordVisibility() {
    setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
    if (!_confirmPasswordFocusNode.hasFocus) {
      _confirmPasswordFocusNode.requestFocus();
    }
    _handleFocusChange();
  }

  void _triggerTransientExpression(MascotExpression expression) {
    _transientExpressionTimer?.cancel();
    setState(() => _expression = expression);
    _transientExpressionTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      _handleFocusChange();
    });
  }

  Future<void> _handleResetPassword() async {
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      _triggerTransientExpression(MascotExpression.surprise);
      return;
    }

    setState(() => _isLoading = true);
    try {
      await widget.repository.api.resetPassword(
        widget.resetToken,
        _passwordController.text,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _triggerTransientExpression(MascotExpression.surprise);
      showAuthError(context, e.message);
      return;
    }
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _expression = MascotExpression.success;
    });

    await Future<void>.delayed(const Duration(milliseconds: 850));
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Đã đổi mật khẩu! Hãy đăng nhập lại.'),
          backgroundColor: AppColors.primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );

    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      expression: _expression,
      lookProgress: 0.0,
      typingEnergy: 0.0,
      onMascotTap: () => _triggerTransientExpression(MascotExpression.greeting),
      card: ResetPasswordForm(
        formKey: _formKey,
        email: widget.email,
        passwordController: _passwordController,
        confirmPasswordController: _confirmPasswordController,
        passwordFocusNode: _passwordFocusNode,
        confirmPasswordFocusNode: _confirmPasswordFocusNode,
        obscurePassword: _obscurePassword,
        obscureConfirmPassword: _obscureConfirmPassword,
        isLoading: _isLoading,
        onTogglePasswordVisibility: _togglePasswordVisibility,
        onToggleConfirmPasswordVisibility: _toggleConfirmPasswordVisibility,
        onSubmit: _handleResetPassword,
      ),
    );
  }
}
