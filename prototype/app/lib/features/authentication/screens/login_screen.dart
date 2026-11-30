import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/mock_repository.dart';
import '../../../screens/survey_screen.dart';
import '../animations/mascot_animation.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/login_form.dart';
import 'register_screen.dart';

/// Màn hình đăng nhập WeeSay với mèo tốt nghiệp tương tác bám mép thẻ.
class LoginScreen extends StatefulWidget {
  final MockRepository repository;

  const LoginScreen({super.key, required this.repository});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController(text: 'quan.ha@example.com');
  final _passwordController = TextEditingController(text: '123456');
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  MascotExpression _expression = MascotExpression.greeting;
  double _lookProgress = 0.0;
  double _emailTypingEnergy = 0.0;
  bool _obscurePassword = true;
  bool _isLoading = false;
  Timer? _transientExpressionTimer;

  @override
  void initState() {
    super.initState();

    _emailFocusNode.addListener(_updateMascotFromFocus);
    _passwordFocusNode.addListener(_updateMascotFromFocus);
    _emailController.addListener(_updateLookFromEmail);

    _transientExpressionTimer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      if (_expression == MascotExpression.greeting) {
        _updateMascotFromFocus();
      }
    });
  }

  @override
  void dispose() {
    _transientExpressionTimer?.cancel();
    _emailFocusNode.removeListener(_updateMascotFromFocus);
    _passwordFocusNode.removeListener(_updateMascotFromFocus);
    _emailController.removeListener(_updateLookFromEmail);
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _updateLookFromEmail() {
    final metrics = computeMascotLookMetrics(_emailController);
    if ((metrics.lookProgress - _lookProgress).abs() > 0.02 ||
        (metrics.typingEnergy - _emailTypingEnergy).abs() > 0.05) {
      setState(() {
        _lookProgress = metrics.lookProgress;
        _emailTypingEnergy = metrics.typingEnergy;
      });
    }
  }

  void _updateMascotFromFocus() {
    if (_isLoading || _expression == MascotExpression.success) return;

    final MascotExpression next;
    if (_passwordFocusNode.hasFocus) {
      next = _obscurePassword
          ? MascotExpression.password
          : MascotExpression.peeking;
    } else if (_emailFocusNode.hasFocus) {
      next = MascotExpression.looking;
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
    _updateMascotFromFocus();
  }

  void _triggerTransientExpression(MascotExpression expression) {
    _transientExpressionTimer?.cancel();
    setState(() => _expression = expression);
    _transientExpressionTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      _updateMascotFromFocus();
    });
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      _triggerTransientExpression(MascotExpression.surprise);
      return;
    }

    await _completeAuthFlow();
  }

  Future<void> _handleGoogleLogin() async {
    FocusScope.of(context).unfocus();
    await _completeAuthFlow();
  }

  Future<void> _completeAuthFlow() async {
    setState(() => _isLoading = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _expression = MascotExpression.success;
    });

    await Future<void>.delayed(const Duration(milliseconds: 850));
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => SurveyScreen(repository: widget.repository),
      ),
    );
  }

  void _openRegisterScreen() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RegisterScreen(repository: widget.repository),
      ),
    );
  }

  void _showNotice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.darkGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      expression: _expression,
      lookProgress: _lookProgress,
      typingEnergy: _emailTypingEnergy,
      onMascotTap: () =>
          _triggerTransientExpression(MascotExpression.greeting),
      card: LoginForm(
        formKey: _formKey,
        emailController: _emailController,
        passwordController: _passwordController,
        emailFocusNode: _emailFocusNode,
        passwordFocusNode: _passwordFocusNode,
        obscurePassword: _obscurePassword,
        isLoading: _isLoading,
        onTogglePasswordVisibility: _togglePasswordVisibility,
        onForgotPassword: () => _showNotice(
          'Forgot password is not enabled in this prototype yet.',
        ),
        onLogin: _handleLogin,
        onGoogleLogin: _handleGoogleLogin,
        onRegister: _openRegisterScreen,
      ),
    );
  }
}
