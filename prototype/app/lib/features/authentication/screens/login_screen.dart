import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/auth_api.dart';
import '../../../data/mock_repository.dart';
import '../../../models/auth_session.dart';
import '../animations/mascot_animation.dart';
import '../widgets/auth_mode_tabs.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/login_form.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';
import 'welcome_screen.dart';

/// Màn hình đăng nhập WeeSay hỗ trợ Email hoặc Số điện thoại cùng mèo tương tác.
class LoginScreen extends StatefulWidget {
  final MockRepository repository;

  const LoginScreen({super.key, required this.repository});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  AuthIdentityMode _authMode = AuthIdentityMode.email;
  MascotExpression _expression = MascotExpression.greeting;
  double _lookProgress = 0.0;
  double _identityTypingEnergy = 0.0;
  bool _obscurePassword = true;
  bool _isLoading = false;
  Timer? _transientExpressionTimer;

  @override
  void initState() {
    super.initState();

    _emailFocusNode.addListener(_updateMascotFromFocus);
    _phoneFocusNode.addListener(_updateMascotFromFocus);
    _passwordFocusNode.addListener(_updateMascotFromFocus);
    _emailController.addListener(_updateLookFromActiveField);
    _phoneController.addListener(_updateLookFromActiveField);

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
    _phoneFocusNode.removeListener(_updateMascotFromFocus);
    _passwordFocusNode.removeListener(_updateMascotFromFocus);
    _emailController.removeListener(_updateLookFromActiveField);
    _phoneController.removeListener(_updateLookFromActiveField);
    _emailFocusNode.dispose();
    _phoneFocusNode.dispose();
    _passwordFocusNode.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _updateLookFromActiveField() {
    final activeController = _authMode == AuthIdentityMode.email
        ? (_emailFocusNode.hasFocus ? _emailController : null)
        : (_phoneFocusNode.hasFocus ? _phoneController : null);
    if (activeController == null) return;

    final metrics = computeMascotLookMetrics(activeController);
    if ((metrics.lookProgress - _lookProgress).abs() > 0.02 ||
        (metrics.typingEnergy - _identityTypingEnergy).abs() > 0.05) {
      setState(() {
        _lookProgress = metrics.lookProgress;
        _identityTypingEnergy = metrics.typingEnergy;
      });
    }
  }

  void _updateMascotFromFocus() {
    if (_isLoading || _expression == MascotExpression.success) return;

    final bool isLookingIdentity =
        (_authMode == AuthIdentityMode.email && _emailFocusNode.hasFocus) ||
        (_authMode == AuthIdentityMode.phone && _phoneFocusNode.hasFocus);

    final MascotExpression next;
    if (_passwordFocusNode.hasFocus) {
      next = _obscurePassword
          ? MascotExpression.password
          : MascotExpression.peeking;
    } else if (isLookingIdentity) {
      next = MascotExpression.looking;
    } else {
      next = MascotExpression.idle;
    }

    if (next != _expression) {
      setState(() => _expression = next);
    }
    _updateLookFromActiveField();
  }

  void _handleAuthModeChanged(AuthIdentityMode mode) {
    if (mode == _authMode) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _authMode = mode;
      _lookProgress = 0.0;
      _identityTypingEnergy = 0.0;
    });
    _updateMascotFromFocus();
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

    await _signIn(
      () => widget.repository.api.login(
        authIdentifier(_authMode, _emailController, _phoneController),
        _passwordController.text,
      ),
    );
  }

  Future<void> _handleGoogleLogin() async {
    FocusScope.of(context).unfocus();
    await _signIn(widget.repository.api.loginWithGoogle);
  }

  /// Gọi máy chủ, thành công thì lưu phiên và vào app. [request] trả null khi
  /// người học bấm hủy ở màn của Google.
  Future<void> _signIn(Future<AuthSession?> Function() request) async {
    setState(() => _isLoading = true);
    final AuthSession? session;
    try {
      session = await request();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _triggerTransientExpression(MascotExpression.surprise);
      showAuthError(context, e.message);
      return;
    }
    if (!mounted) return;
    if (session == null) {
      setState(() => _isLoading = false);
      return;
    }

    // Lưu phiên để lần mở app sau hiện màn chào mừng (UR-27).
    await widget.repository.saveSession(session);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _expression = MascotExpression.success;
    });

    await Future<void>.delayed(const Duration(milliseconds: 850));
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => homeOrSurvey(widget.repository)),
      (_) => false,
    );
  }

  void _openRegisterScreen() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RegisterScreen(
          repository: widget.repository,
          initialMode: _authMode,
        ),
      ),
    );
  }

  void _openForgotPasswordScreen() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(
          repository: widget.repository,
          initialEmail: _emailController.text.trim(),
          initialPhone: _phoneController.text.trim(),
          recoveryMethod: _authMode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      expression: _expression,
      lookProgress: _lookProgress,
      typingEnergy: _identityTypingEnergy,
      onMascotTap: () => _triggerTransientExpression(MascotExpression.greeting),
      card: LoginForm(
        formKey: _formKey,
        authMode: _authMode,
        emailController: _emailController,
        phoneController: _phoneController,
        passwordController: _passwordController,
        emailFocusNode: _emailFocusNode,
        phoneFocusNode: _phoneFocusNode,
        passwordFocusNode: _passwordFocusNode,
        obscurePassword: _obscurePassword,
        isLoading: _isLoading,
        onAuthModeChanged: _handleAuthModeChanged,
        onTogglePasswordVisibility: _togglePasswordVisibility,
        onForgotPassword: _openForgotPasswordScreen,
        onLogin: _handleLogin,
        onGoogleLogin: _handleGoogleLogin,
        onRegister: _openRegisterScreen,
      ),
    );
  }
}
