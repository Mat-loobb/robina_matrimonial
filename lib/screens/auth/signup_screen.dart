import 'package:flutter/material.dart';
import 'package:country_code_picker/country_code_picker.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/auth_service.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPassController = TextEditingController();

  String _countryCode = '+92';
  String _gender = '';
  DateTime? _dateOfBirth;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  String _fmtDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  Future<void> _pickDOB() async {
    final now = DateTime.now();
    final minAge = DateTime(now.year - 18, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2000, 1, 1),
      firstDate: DateTime(1950),
      lastDate: minAge,
      helpText: 'Select Date of Birth',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            onSurface: Colors.black87,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _dateOfBirth = picked);
  }

  void _createAccount() async {
    if (!_formKey.currentState!.validate()) return;
    if (_gender.isEmpty) {
      showAppSnackBar(context, 'Please select your gender', isError: true);
      return;
    }
    if (_dateOfBirth == null) {
      showAppSnackBar(context, 'Please select your date of birth', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    final result = await AuthService.signup(
      fullName: _nameController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      countryCode: _countryCode,
      password: _passwordController.text,
      gender: _gender.toLowerCase(),
      dateOfBirth: _dateOfBirth!,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success']) {
      Navigator.of(context).pushNamed(
        AppRoutes.signUpVerifyOtp,
        arguments: {
          'email': _emailController.text.trim(),
          'flow': 'signup',
          'password': _passwordController.text,
        },
      );
    } else {
      showAppSnackBar(
        context,
        result['message'] ?? 'Signup failed. Please try again.',
        isError: true,
      );
    }
  }

  void _showGenderPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 16, 20, MediaQuery.of(context).padding.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36, height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                  color: AppColors.grey300,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Select Gender',
                  style: TextStyle(
                      fontFamily: 'Inter', fontSize: 14,
                      fontWeight: FontWeight.w700, color: AppColors.black)),
            ),
            const SizedBox(height: 12),
            ...['Male', 'Female'].map((g) => GestureDetector(
              onTap: () {
                setState(() => _gender = g);
                Navigator.pop(context);
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: _gender == g ? AppColors.primaryLight : AppColors.white,
                  border: Border.all(
                    color: _gender == g ? AppColors.primary : AppColors.grey200,
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      g == 'Male' ? Icons.male_rounded : Icons.female_rounded,
                      size: 18,
                      color: _gender == g ? AppColors.primary : AppColors.grey500,
                    ),
                    const SizedBox(width: 10),
                    Text(g,
                        style: TextStyle(
                            fontFamily: 'Inter', fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: _gender == g ? AppColors.primary : AppColors.black)),
                    if (_gender == g) ...[
                      const Spacer(),
                      const Icon(Icons.check_rounded, color: AppColors.primary, size: 16),
                    ],
                  ],
                ),
              ),
            )),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/signup_bg.jpg',
              fit: BoxFit.cover, width: double.infinity, height: double.infinity),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF1A6B3C).withOpacity(0.30),
                  const Color(0xFF0D4023).withOpacity(0.78),
                ],
              ),
            ),
          ),
          Column(
            children: [
              SizedBox(height: MediaQuery.of(context).padding.top + 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: AppColors.white, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Center(
                        child: Image.asset('assets/images/logo.png',
                            height: 60, fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(26),
                      topRight: Radius.circular(26),
                    ),
                    border: Border(
                        top: BorderSide(color: AppColors.primaryMint, width: 2)),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Join Robina',
                              style: TextStyle(
                                  fontFamily: 'Inter', fontSize: 18,
                                  fontWeight: FontWeight.w700, color: AppColors.black)),
                          const SizedBox(height: 18),
                          CustomTextField(
                            label: 'Full Name',
                            hint: 'Enter your full name',
                            controller: _nameController,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Full name is required'
                                : v.trim().length < 2 ? 'Name too short' : null,
                          ),
                          const SizedBox(height: 14),
                          CustomTextField(
                            label: 'Email Address',
                            hint: 'Enter your email',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) {
                              if (v == null || v.isEmpty) return 'Email is required';
                              if (!v.contains('@') || !v.contains('.'))
                                return 'Enter a valid email';
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          const Text('WhatsApp Number',
                              style: TextStyle(
                                  fontFamily: 'Inter', fontSize: 12,
                                  fontWeight: FontWeight.w600, color: AppColors.grey700)),
                          const SizedBox(height: 6),
                          Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.primary, width: 1.5),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                CountryCodePicker(
                                  onChanged: (c) => setState(
                                          () => _countryCode = c.dialCode ?? '+92'),
                                  initialSelection: 'PK',
                                  favorite: const ['PK', 'GB', 'US', 'AE', 'SA'],
                                  showCountryOnly: false,
                                  showOnlyCountryWhenClosed: false,
                                  alignLeft: false,
                                  textStyle: const TextStyle(
                                      fontFamily: 'Inter', fontSize: 13,
                                      color: AppColors.black),
                                ),
                                SizedBox(
                                    height: 28,
                                    child: VerticalDivider(
                                        color: AppColors.grey300, width: 1)),
                                Expanded(
                                  child: TextFormField(
                                    controller: _phoneController,
                                    keyboardType: TextInputType.phone,
                                    style: const TextStyle(
                                        fontFamily: 'Inter', fontSize: 13,
                                        color: AppColors.black),
                                    decoration: const InputDecoration(
                                      hintText: '3001234567',
                                      hintStyle: TextStyle(
                                          fontFamily: 'Inter', fontSize: 13,
                                          color: AppColors.grey400),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      contentPadding: EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 13),
                                    ),
                                    validator: (v) {
                                      if (v == null || v.isEmpty)
                                        return 'Phone number is required';
                                      if (v.length < 10)
                                        return 'Enter a valid phone number';
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // ── Gender ──────────────────────────────
                          const Text('Gender',
                              style: TextStyle(
                                  fontFamily: 'Inter', fontSize: 12,
                                  fontWeight: FontWeight.w600, color: AppColors.grey700)),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: _showGenderPicker,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 13),
                              decoration: BoxDecoration(
                                border: Border.all(color: AppColors.primary, width: 1.5),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    _gender.isEmpty ? 'Select Gender' : _gender,
                                    style: TextStyle(
                                        fontFamily: 'Inter', fontSize: 13,
                                        color: _gender.isEmpty
                                            ? AppColors.grey400 : AppColors.black),
                                  ),
                                  const Spacer(),
                                  const Icon(Icons.keyboard_arrow_down_rounded,
                                      color: AppColors.grey500, size: 18),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // ── Date of Birth ────────────────────────
                          const Text('Date of Birth',
                              style: TextStyle(
                                  fontFamily: 'Inter', fontSize: 12,
                                  fontWeight: FontWeight.w600, color: AppColors.grey700)),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: _pickDOB,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 13),
                              decoration: BoxDecoration(
                                border: Border.all(color: AppColors.primary, width: 1.5),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.calendar_today_rounded,
                                      size: 16,
                                      color: _dateOfBirth == null
                                          ? AppColors.grey400 : AppColors.primary),
                                  const SizedBox(width: 8),
                                  Text(
                                    _dateOfBirth == null
                                        ? 'Select Date of Birth'
                                        : _fmtDate(_dateOfBirth!),
                                    style: TextStyle(
                                        fontFamily: 'Inter', fontSize: 13,
                                        color: _dateOfBirth == null
                                            ? AppColors.grey400 : AppColors.black),
                                  ),
                                  const Spacer(),
                                  const Icon(Icons.keyboard_arrow_down_rounded,
                                      color: AppColors.grey500, size: 18),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // ── Password ─────────────────────────────
                          CustomTextField(
                            label: 'Password',
                            hint: 'Create password',
                            controller: _passwordController,
                            isPassword: true,
                            validator: (v) {
                              if (v == null || v.isEmpty) return 'Password is required';
                              if (v.length < 8) return 'At least 8 characters required';
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          CustomTextField(
                            label: 'Confirm Password',
                            hint: 'Re-enter password',
                            controller: _confirmPassController,
                            isPassword: true,
                            validator: (v) {
                              if (v == null || v.isEmpty)
                                return 'Please confirm your password';
                              if (v != _passwordController.text)
                                return 'Passwords do not match';
                              return null;
                            },
                          ),
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _createAccount,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                disabledBackgroundColor:
                                AppColors.primary.withOpacity(0.7),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                  width: 20, height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: AppColors.white))
                                  : const Text('Create Account',
                                  style: TextStyle(
                                      fontFamily: 'Inter', fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.white)),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: RichText(
                                text: const TextSpan(
                                  text: 'Already have an account? ',
                                  style: TextStyle(
                                      fontFamily: 'Inter', fontSize: 13,
                                      color: AppColors.grey600),
                                  children: [
                                    TextSpan(
                                      text: 'Sign In',
                                      style: TextStyle(
                                          fontFamily: 'Inter', fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}