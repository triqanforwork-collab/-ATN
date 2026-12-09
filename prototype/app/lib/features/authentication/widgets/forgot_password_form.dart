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
  final String demoOtp;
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
    required this.demoOtp,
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
                demoOtp: demoOtp,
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
        ? "Enter your phone number and we'll send a 6-digit SMS code."
        : "Enter your email and we'll send a 6-digit code.";

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Forgot password?',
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
                      'Send code',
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
                'Remember your password?',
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
  final String demoOtp;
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
    required this.demoOtp,
    required this.onOtpChanged,
    required this.onVerifyOtp,
    required this.onResendCode,
    required this.onChangeIdentity,
  });

  String _formatTimer(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds (${totalSeconds}s)';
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
          'Enter 6-digit code',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Sent to $destination',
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
              'Verification code',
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
                    isExpired ? 'Expired (0s)' : _formatTimer(secondsLeft),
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

        const SizedBox(height: 10),
        Text(
          isPhone
              ? 'Prototype SMS demo code: $demoOtp'
              : 'Prototype demo code: $demoOtp',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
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
                    'Verify code',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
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
              onPressed: isLoading ? null : onResendCode,
              child: const Text('Resend code'),
            ),
            Text(
              '•',
              style: textTheme.bodyMedium?.copyWith(fontSize: 14),
            ),
            TextButton(
              onPressed: isLoading ? null : onChangeIdentity,
              child: Text(isPhone ? 'Change phone' : 'Change email'),
            ),
          ],
        ),
      ],
    );
  }
}
