import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/auth_api.dart';
import '../../../data/mock_repository.dart';
import '../animations/mascot_animation.dart';
import '../widgets/auth_mode_tabs.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/forgot_password_form.dart';
import 'reset_password_screen.dart';

/// Màn hình Quên mật khẩu: nhập Gmail hoặc SĐT -> gửi mã 6 số + đếm ngược 180s -> sang màn đổi mật khẩu.
class ForgotPasswordScreen extends StatefulWidget {
  final MockRepository repository;
  final String initialEmail;
  final String initialPhone;
  final AuthIdentityMode recoveryMethod;

  const ForgotPasswordScreen({
    super.key,
    required this.repository,
    this.initialEmail = '',
    this.initialPhone = '',
    this.recoveryMethod = AuthIdentityMode.email,
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const int _otpDurationSeconds = 180;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  final _emailFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();
  final _otpController = TextEditingController();
  final _otpFocusNode = FocusNode();

  late AuthIdentityMode _recoveryMode;
  MascotExpression _expression = MascotExpression.greeting;
  double _lookProgress = 0.0;
  double _typingEnergy = 0.0;
  bool _isLoading = false;
  bool _isCodeSent = false;
  int _secondsLeft = _otpDurationSeconds;
  String? _otpError;

  Timer? _transientExpressionTimer;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _recoveryMode = widget.recoveryMethod;
    _emailController = TextEditingController(text: widget.initialEmail);
    _phoneController = TextEditingController(text: widget.initialPhone);
    _emailFocusNode.addListener(_updateMascotFromFocus);
    _phoneFocusNode.addListener(_updateMascotFromFocus);
    _emailController.addListener(_updateLookFromIdentity);
    _phoneController.addListener(_updateLookFromIdentity);
    _otpFocusNode.addListener(_updateMascotFromFocus);
    _otpController.addListener(_updateLookFromOtp);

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
    _countdownTimer?.cancel();
    _emailFocusNode.removeListener(_updateMascotFromFocus);
    _phoneFocusNode.removeListener(_updateMascotFromFocus);
    _emailController.removeListener(_updateLookFromIdentity);
    _phoneController.removeListener(_updateLookFromIdentity);
    _otpFocusNode.removeListener(_updateMascotFromFocus);
    _otpController.removeListener(_updateLookFromOtp);
    _emailFocusNode.dispose();
    _phoneFocusNode.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _otpFocusNode.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _updateLookFromIdentity() {
    if (_isCodeSent) return;
    final activeController = _recoveryMode == AuthIdentityMode.phone
        ? _phoneController
        : _emailController;
    final metrics = computeMascotLookMetrics(activeController);
    if ((metrics.lookProgress - _lookProgress).abs() > 0.02 ||
        (metrics.typingEnergy - _typingEnergy).abs() > 0.05) {
      setState(() {
        _lookProgress = metrics.lookProgress;
        _typingEnergy = metrics.typingEnergy;
      });
    }
  }

  void _updateLookFromOtp() {
    if (!_isCodeSent) return;
    final activeIndex = _otpController.text.length.clamp(0, 5);
    final normalized = ((activeIndex / 5.0) * 2.0 - 1.0).clamp(-1.0, 1.0);
    final energy = (_otpController.text.length / 6.0).clamp(0.0, 1.0);
    if ((normalized - _lookProgress).abs() > 0.02 ||
        (energy - _typingEnergy).abs() > 0.05) {
      setState(() {
        _lookProgress = normalized;
        _typingEnergy = energy;
      });
    }
  }

  void _updateMascotFromFocus() {
    if (_isLoading || _expression == MascotExpression.success) return;

    final bool isIdentityFocused =
        (_recoveryMode == AuthIdentityMode.email && _emailFocusNode.hasFocus) ||
        (_recoveryMode == AuthIdentityMode.phone && _phoneFocusNode.hasFocus);
    final bool isLooking =
        (_isCodeSent && _otpFocusNode.hasFocus) ||
        (!_isCodeSent && isIdentityFocused);
    final next = isLooking ? MascotExpression.looking : MascotExpression.idle;

    if (next != _expression) {
      setState(() => _expression = next);
    }
    if (_isCodeSent) {
      _updateLookFromOtp();
    } else {
      _updateLookFromIdentity();
    }
  }

  void _handleRecoveryModeChanged(AuthIdentityMode mode) {
    if (mode == _recoveryMode) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _recoveryMode = mode;
      _lookProgress = 0.0;
      _typingEnergy = 0.0;
    });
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

  void _startCountdown() {
    _countdownTimer?.cancel();
    setState(() => _secondsLeft = _otpDurationSeconds);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() {
          _secondsLeft = 0;
          _otpError = 'Mã đã hết hạn. Hãy bấm Gửi lại mã.';
        });
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  AuthApi get _api => widget.repository.api;

  String get _identifier =>
      authIdentifier(_recoveryMode, _emailController, _phoneController);

  /// Đưa con trỏ vào ô mã. Phải chờ vẽ lại xong, vì ô còn khóa trong lúc gọi
  /// máy chủ và ô đang khóa thì không nhận con trỏ.
  void _focusOtp() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _isCodeSent) _otpFocusNode.requestFocus();
  });

  /// Xin mã, lỗi thì báo và trả false.
  Future<bool> _requestCode() async {
    setState(() => _isLoading = true);
    try {
      await _api.requestOtp(_identifier);
    } on ApiException catch (e) {
      if (!mounted) return false;
      setState(() => _isLoading = false);
      _triggerTransientExpression(MascotExpression.surprise);
      showAuthError(context, e.message);
      return false;
    }
    return mounted;
  }

  Future<void> _handleSendCode() async {
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      _triggerTransientExpression(MascotExpression.surprise);
      return;
    }

    if (!await _requestCode()) return;

    _otpController.clear();
    setState(() {
      _isLoading = false;
      _isCodeSent = true;
      _otpError = null;
      _lookProgress = -1.0;
      _typingEnergy = 0.0;
    });
    _startCountdown();
    _triggerTransientExpression(MascotExpression.greeting);

    _focusOtp();
  }

  Future<void> _handleResendCode() async {
    if (!await _requestCode() || !mounted) return;

    _otpController.clear();
    setState(() {
      _isLoading = false;
      _otpError = null;
    });
    _focusOtp();
    _startCountdown();
    _triggerTransientExpression(MascotExpression.greeting);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Đã yêu cầu gửi mã mới. Mã cũ không dùng được nữa.'),
          backgroundColor: AppColors.darkGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _handleOtpChanged(String value) {
    if (_otpError != null) {
      setState(() => _otpError = null);
    }
  }

  Future<void> _handleVerifyOtp() async {
    if (_secondsLeft <= 0) {
      setState(() => _otpError = 'Mã đã hết hạn. Hãy bấm Gửi lại mã.');
      _triggerTransientExpression(MascotExpression.surprise);
      return;
    }

    final code = _otpController.text.trim();
    if (code.length < 6) {
      setState(() => _otpError = 'Hãy nhập đủ 6 số.');
      _triggerTransientExpression(MascotExpression.surprise);
      return;
    }

    setState(() {
      _isLoading = true;
      _otpError = null;
    });
    final String resetToken;
    try {
      resetToken = await _api.verifyOtp(_identifier, code);
    } on ApiException catch (e) {
      if (!mounted) return;
      _otpController.clear();
      setState(() {
        _isLoading = false;
        _otpError = e.message;
      });
      _focusOtp();
      _triggerTransientExpression(MascotExpression.surprise);
      return;
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    _countdownTimer?.cancel();

    setState(() {
      _isLoading = false;
      _expression = MascotExpression.success;
    });

    await Future<void>.delayed(const Duration(milliseconds: 750));
    if (!mounted) return;

    final targetDisplay = _recoveryMode == AuthIdentityMode.phone
        ? formatVietnamPhone(_phoneController.text)
        : _emailController.text.trim();

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResetPasswordScreen(
          repository: widget.repository,
          email: targetDisplay,
          resetToken: resetToken,
        ),
      ),
    );
  }

  void _handleChangeIdentity() {
    _countdownTimer?.cancel();
    _otpController.clear();
    setState(() {
      _isCodeSent = false;
      _otpError = null;
      _secondsLeft = _otpDurationSeconds;
    });
    _updateMascotFromFocus();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      expression: _expression,
      lookProgress: _lookProgress,
      typingEnergy: _typingEnergy,
      onMascotTap: () => _triggerTransientExpression(MascotExpression.greeting),
      card: ForgotPasswordForm(
        formKey: _formKey,
        recoveryMode: _recoveryMode,
        emailController: _emailController,
        phoneController: _phoneController,
        emailFocusNode: _emailFocusNode,
        phoneFocusNode: _phoneFocusNode,
        otpController: _otpController,
        otpFocusNode: _otpFocusNode,
        isLoading: _isLoading,
        isCodeSent: _isCodeSent,
        secondsLeft: _secondsLeft,
        otpError: _otpError,
        onRecoveryModeChanged: _handleRecoveryModeChanged,
        onOtpChanged: _handleOtpChanged,
        onSendCode: _handleSendCode,
        onVerifyOtp: _handleVerifyOtp,
        onResendCode: _handleResendCode,
        onChangeIdentity: _handleChangeIdentity,
        onBackToLogin: () => Navigator.of(context).pop(),
      ),
    );
  }
}
