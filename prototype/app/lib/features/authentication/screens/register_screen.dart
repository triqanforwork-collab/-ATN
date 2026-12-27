import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/auth_api.dart';
import '../../../data/mock_repository.dart';
import '../../../models/auth_session.dart';
import '../animations/mascot_animation.dart';
import '../widgets/auth_mode_tabs.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/register_form.dart';
import 'welcome_screen.dart';

/// Màn hình đăng ký tài khoản WeeSay hỗ trợ Email hoặc Số điện thoại.
class RegisterScreen extends StatefulWidget {
  final MockRepository repository;
  final AuthIdentityMode initialMode;

  const RegisterScreen({
    super.key,
    required this.repository,
    this.initialMode = AuthIdentityMode.email,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _nameFocusNode = FocusNode();
  final _emailFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();

  late AuthIdentityMode _authMode;
  MascotExpression _expression = MascotExpression.greeting;
  double _lookProgress = 0.0;
  double _typingEnergy = 0.0;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  Timer? _transientExpressionTimer;

  @override
  void initState() {
    super.initState();
    _authMode = widget.initialMode;

    _nameFocusNode.addListener(_handleFocusChange);
    _emailFocusNode.addListener(_handleFocusChange);
    _phoneFocusNode.addListener(_handleFocusChange);
    _passwordFocusNode.addListener(_handleFocusChange);
    _confirmPasswordFocusNode.addListener(_handleFocusChange);

    _nameController.addListener(_updateLookFromActiveField);
    _emailController.addListener(_updateLookFromActiveField);
    _phoneController.addListener(_updateLookFromActiveField);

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
    _nameFocusNode.removeListener(_handleFocusChange);
    _emailFocusNode.removeListener(_handleFocusChange);
    _phoneFocusNode.removeListener(_handleFocusChange);
    _passwordFocusNode.removeListener(_handleFocusChange);
    _confirmPasswordFocusNode.removeListener(_handleFocusChange);
    _nameController.removeListener(_updateLookFromActiveField);
    _emailController.removeListener(_updateLookFromActiveField);
    _phoneController.removeListener(_updateLookFromActiveField);

    _nameFocusNode.dispose();
    _emailFocusNode.dispose();
    _phoneFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();

    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _updateLookFromActiveField() {
    final TextEditingController? activeController;
    if (_nameFocusNode.hasFocus) {
      activeController = _nameController;
    } else if (_authMode == AuthIdentityMode.email &&
        _emailFocusNode.hasFocus) {
      activeController = _emailController;
    } else if (_authMode == AuthIdentityMode.phone &&
        _phoneFocusNode.hasFocus) {
      activeController = _phoneController;
    } else {
      activeController = null;
    }
    if (activeController == null) return;

    final metrics = computeMascotLookMetrics(activeController);
    if ((metrics.lookProgress - _lookProgress).abs() > 0.02 ||
        (metrics.typingEnergy - _typingEnergy).abs() > 0.05) {
      setState(() {
        _lookProgress = metrics.lookProgress;
        _typingEnergy = metrics.typingEnergy;
      });
    }
  }

  void _handleFocusChange() {
    if (_isLoading || _expression == MascotExpression.success) return;

    final bool isLookingIdentity =
        _nameFocusNode.hasFocus ||
        (_authMode == AuthIdentityMode.email && _emailFocusNode.hasFocus) ||
        (_authMode == AuthIdentityMode.phone && _phoneFocusNode.hasFocus);

    final MascotExpression next;
    if (_passwordFocusNode.hasFocus) {
      next = _obscurePassword
          ? MascotExpression.password
          : MascotExpression.peeking;
    } else if (_confirmPasswordFocusNode.hasFocus) {
      next = _obscureConfirmPassword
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
      _typingEnergy = 0.0;
    });
    _handleFocusChange();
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

  Future<void> _handleRegister() async {
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      _triggerTransientExpression(MascotExpression.surprise);
      return;
    }

    await _signIn(
      () => widget.repository.api.register(
        _nameController.text.trim(),
        authIdentifier(_authMode, _emailController, _phoneController),
        _passwordController.text,
      ),
    );
  }

  Future<void> _handleGoogleSignUp() async {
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

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      expression: _expression,
      lookProgress: _lookProgress,
      typingEnergy: _typingEnergy,
      onMascotTap: () => _triggerTransientExpression(MascotExpression.greeting),
      card: RegisterForm(
        formKey: _formKey,
        authMode: _authMode,
        nameController: _nameController,
        emailController: _emailController,
        phoneController: _phoneController,
        passwordController: _passwordController,
        confirmPasswordController: _confirmPasswordController,
        nameFocusNode: _nameFocusNode,
        emailFocusNode: _emailFocusNode,
        phoneFocusNode: _phoneFocusNode,
        passwordFocusNode: _passwordFocusNode,
        confirmPasswordFocusNode: _confirmPasswordFocusNode,
        obscurePassword: _obscurePassword,
        obscureConfirmPassword: _obscureConfirmPassword,
        isLoading: _isLoading,
        onAuthModeChanged: _handleAuthModeChanged,
        onTogglePasswordVisibility: _togglePasswordVisibility,
        onToggleConfirmPasswordVisibility: _toggleConfirmPasswordVisibility,
        onRegister: _handleRegister,
        onGoogleSignUp: _handleGoogleSignUp,
        onBackToLogin: () => Navigator.of(context).pop(),
      ),
    );
  }
}
