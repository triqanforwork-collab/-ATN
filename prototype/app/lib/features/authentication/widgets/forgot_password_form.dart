import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import 'auth_mode_tabs.dart';
import 'auth_scaffold.dart';

/// Thẻ form Quên mật khẩu: bước 1 nhập Gmail/SĐT, bước 2 nhập mã OTP 6 số + đếm ngược 180s.
class ForgotPasswordForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final AuthIdentityMode recoveryMode;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final FocusNode emailFocusNode;
  final FocusNode phoneFocusNode;
  final TextEditingController otpController;
  final FocusNode otpFocusNode;
  final bool isLoading;
  final bool isCodeSent;
  final int secondsLeft;
  final String? otpError;
  final ValueChanged<AuthIdentityMode> onRecoveryModeChanged;
  final ValueChanged<String> onOtpChanged;
  final VoidCallback onSendCode;
  final VoidCallback onVerifyOtp;
  final VoidCallback onResendCode;
  final VoidCallback onChangeIdentity;
  final VoidCallback onBackToLogin;

  const ForgotPasswordForm({
    super.key,
    required this.formKey,
    required this.recoveryMode,
    required this.emailController,
    required this.phoneController,
    required this.emailFocusNode,
    required this.phoneFocusNode,
    required this.otpController,
    required this.otpFocusNode,
    required this.isLoading,
    required this.isCodeSent,
    required this.secondsLeft,
    required this.otpError,
    required this.onRecoveryModeChanged,
    required this.onOtpChanged,
    required this.onSendCode,
    required this.onVerifyOtp,
    required this.onResendCode,
    required this.onChangeIdentity,
    required this.onBackToLogin,
  });

  @override
  Widget build(BuildContext context) {
    final destination = recoveryMode == AuthIdentityMode.phone
        ? formatVietnamPhone(phoneController.text)
        : emailController.text.trim();

    return AuthCard(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: isCodeSent
            ? _OtpVerificationView(
                key: const ValueKey('otp_verification'),
                recoveryMode: recoveryMode,
                destination: destination,
                otpController: otpController,
                otpFocusNode: otpFocusNode,
                isLoading: isLoading,
                secondsLeft: secondsLeft,
                otpError: otpError,
                onOtpChanged: onOtpChanged,
                onVerifyOtp: onVerifyOtp,
                onResendCode: onResendCode,
                onChangeIdentity: onChangeIdentity,
              )
            : _IdentityRequestView(
                key: const ValueKey('otp_request'),
                formKey: formKey,
                recoveryMode: recoveryMode,
                emailController: emailController,
                phoneController: phoneController,
                emailFocusNode: emailFocusNode,
                phoneFocusNode: phoneFocusNode,
                isLoading: isLoading,
                onRecoveryModeChanged: onRecoveryModeChanged,
                onSendCode: onSendCode,
                onBackToLogin: onBackToLogin,
              ),
      ),
    );
  }
}

class _IdentityRequestView extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final AuthIdentityMode recoveryMode;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final FocusNode emailFocusNode;
  final FocusNode phoneFocusNode;
  final bool isLoading;
  final ValueChanged<AuthIdentityMode> onRecoveryModeChanged;
  final VoidCallback onSendCode;
  final VoidCallback onBackToLogin;

  const _IdentityRequestView({
    super.key,
    required this.formKey,
    required this.recoveryMode,
    required this.emailController,
    required this.phoneController,
    required this.emailFocusNode,
    required this.phoneFocusNode,
    required this.isLoading,
    required this.onRecoveryModeChanged,
    required this.onSendCode,
    required this.onBackToLogin,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final subtitle = recoveryMode == AuthIdentityMode.phone
        ? 'Nhập số điện thoại, WeeSay sẽ gửi mã SMS 6 số.'
        : 'Nhập email, WeeSay sẽ gửi mã 6 số.';

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Quên mật khẩu?',
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(
              fontSize: 27,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(fontSize: 15),
          ),
          const SizedBox(height: 18),
          AuthModeTabs(
            selectedMode: recoveryMode,
            onModeChanged: onRecoveryModeChanged,
            enabled: !isLoading,
          ),
          const SizedBox(height: 16),
          AuthIdentityField(
            mode: recoveryMode,
            emailController: emailController,
            phoneController: phoneController,
            emailFocusNode: emailFocusNode,
            phoneFocusNode: phoneFocusNode,
            enabled: !isLoading,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => onSendCode(),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: isLoading ? null : onSendCode,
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
                      'Gửi mã',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Đã nhớ mật khẩu?',
                style: textTheme.bodyMedium?.copyWith(fontSize: 14),
              ),
              TextButton(
                onPressed: isLoading ? null : onBackToLogin,
                child: const Text('Đăng nhập'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OtpVerificationView extends StatelessWidget {
  final AuthIdentityMode recoveryMode;
  final String destination;
  final TextEditingController otpController;
  final FocusNode otpFocusNode;
  final bool isLoading;
  final int secondsLeft;
  final String? otpError;
  final ValueChanged<String> onOtpChanged;
  final VoidCallback onVerifyOtp;
  final VoidCallback onResendCode;
  final VoidCallback onChangeIdentity;

  const _OtpVerificationView({
    super.key,
    required this.recoveryMode,
    required this.destination,
    required this.otpController,
    required this.otpFocusNode,
    required this.isLoading,
    required this.secondsLeft,
    required this.otpError,
    required this.onOtpChanged,
    required this.onVerifyOtp,
    required this.onResendCode,
    required this.onChangeIdentity,
  });

  String _formatTimer(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds ($totalSeconds giây)';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bool isExpired = secondsLeft <= 0;
    final bool hasError = otpError != null;
    final bool isPhone = recoveryMode == AuthIdentityMode.phone;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Nhập mã 6 số',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Nếu $destination đã có tài khoản WeeSay, mã sẽ tới trong giây '
          'lát.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(fontSize: 14),
        ),
        const SizedBox(height: 14),

        // Thanh nhãn + đồng hồ đếm ngược 180s (3 phút) ngay cạnh ô nhập mã.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            const Text(
              'Mã xác minh',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isExpired
                    ? AppColors.errorRed.withValues(alpha: 0.1)
                    : AppColors.lightMint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 14,
                    color: isExpired
                        ? AppColors.errorRed
                        : AppColors.primaryGreen,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isExpired ? 'Hết hạn (0 giây)' : _formatTimer(secondsLeft),
                    style: TextStyle(
                      color: isExpired
                          ? AppColors.errorRed
                          : AppColors.primaryGreen,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 6 ô vuông hiển thị kết hợp 1 TextField ẩn phía trên để không bao giờ rơi phím trên Android IME.
        ListenableBuilder(
          listenable: Listenable.merge([otpController, otpFocusNode]),
          builder: (context, _) {
            final code = otpController.text;
            final hasFocus = otpFocusNode.hasFocus;
            final activeIndex = code.length.clamp(0, 5);

            return Stack(
              children: [
                Row(
                  children: List.generate(6, (index) {
                    final digit = index < code.length ? code[index] : '';
                    final isCurrent = hasFocus && index == activeIndex;
                    final showCursor = isCurrent && digit.isEmpty && !isExpired;

                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: index < 5 ? 6 : 0),
                        child: AnimatedContainer(
                          key: ValueKey('otp_box_$index'),
                          duration: const Duration(milliseconds: 140),
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: hasError
                                ? AppColors.errorRed.withValues(alpha: 0.05)
                                : AppColors.inputFill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: hasError
                                  ? AppColors.errorRed
                                  : isCurrent
                                  ? AppColors.primaryGreen
                                  : AppColors.border,
                              width: isCurrent ? 2.0 : 1.5,
                            ),
                          ),
                          child: showCursor
                              ? Container(
                                  width: 2,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryGreen,
                                    borderRadius: BorderRadius.circular(1),
                                  ),
                                )
                              : Text(
                                  digit,
                                  style: const TextStyle(
                                    color: AppColors.darkGreen,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                    );
                  }),
                ),
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.0,
                    child: TextField(
                      key: const ValueKey('otp_input_field'),
                      controller: otpController,
                      focusNode: otpFocusNode,
                      enabled: !isLoading && !isExpired,
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      enableInteractiveSelection: false,
                      showCursor: false,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onChanged: onOtpChanged,
                      onSubmitted: (_) => onVerifyOtp(),
                      decoration: const InputDecoration(
                        counterText: '',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),

        if (otpError != null) ...[
          const SizedBox(height: 10),
          Text(
            otpError!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.errorRed,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],

        if (!isPhone) ...[
          const SizedBox(height: 10),
          const Text(
            'Không thấy thư? Bạn xem thêm trong mục Spam.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 18),

        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: isLoading || isExpired ? null : onVerifyOtp,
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
                    'Xác minh mã',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            TextButton(
              // Máy chủ chỉ gửi mã mới sau 60 giây, tức là khi mã cũ còn 120 giây.
              onPressed: isLoading || secondsLeft > 120 ? null : onResendCode,
              child: Text(
                secondsLeft > 120
                    ? 'Gửi lại mã sau ${secondsLeft - 120} giây'
                    : 'Gửi lại mã',
              ),
            ),
            Text('•', style: textTheme.bodyMedium?.copyWith(fontSize: 14)),
            TextButton(
              onPressed: isLoading ? null : onChangeIdentity,
              child: Text(isPhone ? 'Đổi số điện thoại' : 'Đổi email'),
            ),
          ],
        ),
      ],
    );
  }
}
