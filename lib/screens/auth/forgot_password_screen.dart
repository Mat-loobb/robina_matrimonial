import 'package:flutter/material.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/auth_service.dart';

// ─── FORGOT PASSWORD ──────────────────────────────────────────
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState
    extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  String? _emailError;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _sendOtp() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _emailError = 'Email is required');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() =>
      _emailError = 'Enter a valid email address');
      return;
    }

    setState(() {
      _emailError = null;
      _isLoading = true;
    });

    final result =
    await AuthService.forgotPassword(email: email);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success']) {
      Navigator.of(context).pushNamed(
        AppRoutes.verifyOtp,
        arguments: {'email': email, 'flow': 'forgot'},
      );
    } else {
      showAppSnackBar(
        context,
        result['message'] ?? 'Failed to send OTP',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar:
      const CustomAppBar(title: 'Forgot Password'),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            const Text(
              'Enter your email to receive a verification code',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: AppColors.grey600,
              ),
            ),
            const SizedBox(height: 20),
            CustomTextField(
              label: 'Email Address',
              hint: 'Enter your email',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              errorText: _emailError,
              onChanged: (_) =>
                  setState(() => _emailError = null),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _sendOtp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor:
                  AppColors.primary.withOpacity(0.7),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(10)),
                ),
                child: _isLoading
                    ? const SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.white,
                  ),
                )
                    : const Text(
                  'Send OTP',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.white,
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

// ─── VERIFY OTP ───────────────────────────────────────────────
class VerifyOtpScreen extends StatefulWidget {
  final String email;
  final String flow;
  final String password; // ✅ password field add

  const VerifyOtpScreen({
    super.key,
    required this.email,
    required this.flow,
    this.password = '', // ✅ default empty
  });

  @override
  State<VerifyOtpScreen> createState() =>
      _VerifyOtpScreenState();
}

class _VerifyOtpScreenState
    extends State<VerifyOtpScreen> {
  final TextEditingController _otpController =
  TextEditingController();
  String? _otpError;
  bool _isLoading = false;
  bool _isResending = false;
  String _otp = '';

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  // ✅ OTP verify + auto login for signup
  void _verify() async {
    if (_otp.length < 6) {
      setState(() => _otpError =
      'Please enter the complete 6-digit code');
      return;
    }
    setState(() {
      _otpError = null;
      _isLoading = true;
    });

    // Step 1 — OTP verify
    final verifyResult = await AuthService.verifyOtp(
      email: widget.email,
      otp: _otp,
      flow: widget.flow,
    );

    if (!mounted) return;

    if (!verifyResult['success']) {
      setState(() {
        _isLoading = false;
        _otpError =
            verifyResult['message'] ?? 'Invalid OTP';
      });
      return;
    }

    // Forgot password flow
    if (widget.flow == 'forgot') {
      setState(() => _isLoading = false);
      Navigator.of(context).pushNamed(
        AppRoutes.resetPassword,
        arguments: {
          'email': widget.email,
          'otp': _otp,
        },
      );
      return;
    }

    // ✅ Signup flow — auto login
    if (widget.password.isNotEmpty) {
      final loginResult = await AuthService.login(
        email: widget.email,
        password: widget.password,
        rememberMe: false,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (loginResult['success']) {
        showAppSnackBar(
            context, 'Email verified successfully!');
        Navigator.of(context)
            .pushReplacementNamed(AppRoutes.profileSetup);
      } else {
        showAppSnackBar(
            context,
            'Verified! Please login to continue.');
        Navigator.of(context)
            .pushNamedAndRemoveUntil(
            AppRoutes.login, (_) => false);
      }
    } else {
      // Password nahi mila — login screen pe bhejo
      setState(() => _isLoading = false);
      showAppSnackBar(
          context, 'Email verified! Please login.');
      Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.login, (_) => false);
    }
  }

  void _resend() async {
    setState(() => _isResending = true);

    final result = await AuthService.resendOtp(
      email: widget.email,
      flow: widget.flow,
    );

    if (!mounted) return;
    setState(() => _isResending = false);

    showAppSnackBar(
      context,
      result['success']
          ? 'OTP resent to ${widget.email}'
          : result['message'] ?? 'Failed to resend OTP',
      isError: !result['success'],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: const CustomAppBar(title: 'Verify OTP'),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Text(
              widget.flow == 'signup'
                  ? 'A code was sent to ${widget.email}'
                  : 'Enter the 6-digit code sent to your email',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: AppColors.grey600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.email,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 28),
            PinCodeTextField(
              appContext: context,
              length: 6,
              controller: _otpController,
              keyboardType: TextInputType.number,
              animationType: AnimationType.scale,
              onChanged: (v) {
                setState(() {
                  _otp = v;
                  _otpError = null;
                });
              },
              pinTheme: PinTheme(
                shape: PinCodeFieldShape.box,
                borderRadius: BorderRadius.circular(10),
                fieldHeight: 50,
                fieldWidth: 46,
                activeFillColor: AppColors.white,
                inactiveFillColor: AppColors.white,
                selectedFillColor: AppColors.primaryLight,
                activeColor: AppColors.primary,
                inactiveColor: AppColors.grey300,
                selectedColor: AppColors.primary,
              ),
              enableActiveFill: true,
              textStyle: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            if (_otpError != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.error_outline,
                      color: AppColors.error, size: 13),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _otpError!,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _verify,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor:
                  AppColors.primary.withOpacity(0.7),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(10)),
                ),
                child: _isLoading
                    ? const SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.white,
                  ),
                )
                    : const Text(
                  'Verify',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: _isResending
                  ? const SizedBox(
                width: 18, height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              )
                  : GestureDetector(
                onTap: _resend,
                child: RichText(
                  text: const TextSpan(
                    text: "Didn't receive code? ",
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: AppColors.grey500,
                    ),
                    children: [
                      TextSpan(
                        text: 'Resend',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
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

// ─── RESET PASSWORD ───────────────────────────────────────────
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState
    extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPassController = TextEditingController();
  final _confirmPassController = TextEditingController();
  bool _isLoading = false;
  String _email = '';
  String _otp = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments
    as Map<String, dynamic>?;
    if (args != null) {
      _email = args['email'] ?? '';
      _otp = args['otp'] ?? '';
    }
  }

  @override
  void dispose() {
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  void _resetPassword() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final result = await AuthService.resetPassword(
      email: _email,
      otp: _otp,
      newPassword: _newPassController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success']) {
      Navigator.of(context)
          .pushReplacementNamed(AppRoutes.resetSuccess);
    } else {
      showAppSnackBar(
        context,
        result['message'] ?? 'Failed to reset password',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar:
      const CustomAppBar(title: 'Reset Password'),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              const Text(
                'Set New Password',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Must be at least 8 characters',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: AppColors.grey500,
                ),
              ),
              const SizedBox(height: 20),
              CustomTextField(
                label: 'New Password',
                hint: 'Enter new password',
                controller: _newPassController,
                isPassword: true,
                validator: (v) {
                  if (v == null || v.isEmpty)
                    return 'Password is required';
                  if (v.length < 8)
                    return 'At least 8 characters required';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              CustomTextField(
                label: 'Confirm Password',
                hint: 'Re-enter new password',
                controller: _confirmPassController,
                isPassword: true,
                validator: (v) {
                  if (v == null || v.isEmpty)
                    return 'Please confirm your password';
                  if (v != _newPassController.text)
                    return 'Passwords do not match';
                  return null;
                },
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed:
                  _isLoading ? null : _resetPassword,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor:
                    AppColors.primary.withOpacity(0.7),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(10)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                    width: 20, height: 20,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.white,
                    ),
                  )
                      : const Text(
                    'Reset Password',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.white,
                    ),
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

// ─── RESET SUCCESS ────────────────────────────────────────────
class ResetSuccessScreen extends StatelessWidget {
  const ResetSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: const CustomAppBar(
          title: 'Reset Password',
          showBackButton: false),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 76, height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryLight,
                  border: Border.all(
                      color: AppColors.primaryMint,
                      width: 2),
                ),
                child: const Icon(Icons.check_rounded,
                    color: AppColors.primary, size: 36),
              ),
              const SizedBox(height: 20),
              const Text(
                'Password Reset Successful',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              const Text(
                'Your password has been reset successfully.\nYou can now login with your new password.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: AppColors.grey600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () =>
                      Navigator.of(context)
                          .pushNamedAndRemoveUntil(
                          AppRoutes.login,
                              (_) => false),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(10)),
                  ),
                  child: const Text(
                    'Back to Login',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.white,
                    ),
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