import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/profile_service.dart';
import '../../services/auth_service.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_client.dart';
import '../../utils/api_constants.dart';
import '../profile_setup/profile_setup_screen.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  Map<String, dynamic>? _profile;
  bool _isLoading = true;
  bool _hasError = false;

  // ✅ FIX 2: Local file for instant preview
  File? _localPhoto;
  bool _isUploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    final result = await ProfileService.getMyProfile();

    if (!mounted) return;

    if (result['success']) {
      setState(() {
        _profile = result['data'];
        _isLoading = false;
      });
    } else {
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  // ✅ FIX 2: Pick image → instantly show local file → upload in background
  Future<void> _pickAndUploadPhoto() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;

      final file = File(picked.path);

      // ✅ Instantly show local image — no loading wait
      setState(() {
        _localPhoto = file;
        _isUploadingPhoto = true;
      });

      final result = await ProfileService.uploadPhoto(file);

      if (!mounted) return;

      if (result['success']) {
        // ✅ After upload, refresh profile to get network URL
        final profileResult = await ProfileService.getMyProfile();
        if (mounted && profileResult['success']) {
          setState(() {
            _profile = profileResult['data'];
            _localPhoto = null; // clear local, use network now
            _isUploadingPhoto = false;
          });
        } else {
          setState(() => _isUploadingPhoto = false);
        }
        if (mounted) showAppSnackBar(context, 'Photo updated!');
      } else {
        // ✅ Upload failed — revert local preview
        setState(() {
          _localPhoto = null;
          _isUploadingPhoto = false;
        });
        if (mounted)
          showAppSnackBar(
              context, result['message'] ?? 'Upload failed',
              isError: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _localPhoto = null;
          _isUploadingPhoto = false;
        });
        showAppSnackBar(context, 'Failed to pick image',
            isError: true);
      }
    }
  }

  // ✅ Edit profile bottom sheet — FIX 1: camera icon se photo pick, photo tap se nahi
  void _showEditProfile() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileSetupScreen(
          isEditMode: true,
          existingProfile: _profile,
        ),
      ),
    ).then((updated) {
      if (updated == true) {
        _loadProfile();
      }
    });
  }

  void _showChangePassword(BuildContext context) {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        bool isSaving = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) => AnimatedPadding(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: SingleChildScrollView(
              child: Padding(
                padding:
                const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40, height: 4,
                        margin:
                        const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                            color: AppColors.grey300,
                            borderRadius:
                            BorderRadius.circular(2)),
                      ),
                    ),
                    const Text('Change Password',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        )),
                    const SizedBox(height: 20),
                    _PassField(
                        label: 'Current Password',
                        hint: 'Enter current password',
                        controller: currentCtrl),
                    const SizedBox(height: 14),
                    _PassField(
                        label: 'New Password',
                        hint: 'Enter new password',
                        controller: newCtrl),
                    const SizedBox(height: 14),
                    _PassField(
                        label: 'Confirm New Password',
                        hint: 'Re-enter new password',
                        controller: confirmCtrl),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        onPressed: isSaving
                            ? null
                            : () async {
                          if (currentCtrl.text.isEmpty) {
                            showAppSnackBar(ctx,
                                'Enter current password',
                                isError: true);
                            return;
                          }
                          if (newCtrl.text.length < 8) {
                            showAppSnackBar(ctx,
                                'New password must be at least 8 characters',
                                isError: true);
                            return;
                          }
                          if (newCtrl.text !=
                              confirmCtrl.text) {
                            showAppSnackBar(ctx,
                                'Passwords do not match',
                                isError: true);
                            return;
                          }
                          setSheetState(
                                  () => isSaving = true);

                          try {
                            final response =
                            await ApiClient.post(
                              ApiConstants.changePassword,
                              data: {
                                'current_password':
                                currentCtrl.text,
                                'new_password': newCtrl.text,
                              },
                            );

                            if (!mounted) return;
                            setSheetState(
                                    () => isSaving = false);

                            if (response.statusCode ==
                                200 ||
                                response.data['success'] ==
                                    true) {
                              Navigator.pop(sheetCtx);
                              showAppSnackBar(context,
                                  'Password updated!');
                            } else {
                              showAppSnackBar(
                                ctx,
                                response.data['detail'] ??
                                    'Failed to update',
                                isError: true,
                              );
                            }
                          } catch (e) {
                            if (!mounted) return;
                            setSheetState(
                                    () => isSaving = false);
                            String errMsg =
                                'Failed to update password';
                            try {
                              final err = e as dynamic;
                              errMsg = err.response
                                  ?.data['detail'] ??
                                  errMsg;
                            } catch (_) {}
                            showAppSnackBar(ctx, errMsg,
                                isError: true);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(10)),
                        ),
                        child: isSaving
                            ? const SizedBox(
                          width: 20, height: 20,
                          child:
                          CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                            : const Text('Update Password',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.white,
                            )),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _confirmLogout(BuildContext context) {
    _showConfirmSheet(
      context: context,
      icon: Icons.logout_rounded,
      title: 'Logout',
      message: 'Are you sure you want to logout?',
      confirmText: 'Logout',
      isDanger: false,
      onConfirm: () async {
        await context.read<AuthProvider>().logout();
        if (!mounted) return;
        Navigator.of(context).pushNamedAndRemoveUntil(
            AppRoutes.login, (_) => false);
      },
    );
  }

  void _confirmDeleteAccount(BuildContext context) {
    _showConfirmSheet(
      context: context,
      icon: Icons.delete_outline_rounded,
      title: 'Delete Account',
      message:
      'This will permanently delete your account and all your data. This action cannot be undone.',
      confirmText: 'Delete Account',
      isDanger: true,
      onConfirm: () async {
        final result = await AuthService.deleteAccount();
        if (!mounted) return;
        if (result['success']) {
          Navigator.of(context).pushNamedAndRemoveUntil(
              AppRoutes.login, (_) => false);
        } else {
          showAppSnackBar(
            context,
            result['message'] ?? 'Failed to delete account',
            isError: true,
          );
        }
      },
    );
  }

  void _showConfirmSheet({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String message,
    required String confirmText,
    required bool isDanger,
    required VoidCallback onConfirm,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20,
            MediaQuery.of(context).padding.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                  color: AppColors.grey300,
                  borderRadius: BorderRadius.circular(2)),
            ),
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: (isDanger
                    ? AppColors.error
                    : AppColors.primary)
                    .withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon,
                  size: 26,
                  color: isDanger
                      ? AppColors.error
                      : AppColors.primary),
            ),
            const SizedBox(height: 14),
            Text(title,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                )),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: AppColors.grey600,
                  height: 1.5,
                )),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  onConfirm();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                  isDanger ? AppColors.error : AppColors.primary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(confirmText,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.white,
                    )),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(
                      color: AppColors.grey300, width: 1.5),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Cancel',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.grey600,
                    )),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPrivacyPolicy(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (_, ctrl) => Column(
          children: [
            Container(
              width: 40, height: 4,
              margin:
              const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                  color: AppColors.grey300,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Privacy Policy',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black,
                    )),
              ),
            ),
            const Divider(color: AppColors.grey200),
            Expanded(
              child: ListView(
                controller: ctrl,
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 8),
                children: const [
                  _PolicySection(
                    title: 'Data Collection',
                    body:
                    'We collect information you provide directly to us, such as your name, email, profile details, and preferences.',
                  ),
                  _PolicySection(
                    title: 'How We Use Your Data',
                    body:
                    'Your data is used to match you with compatible partners and improve your experience.',
                  ),
                  _PolicySection(
                    title: 'Data Security',
                    body:
                    'We implement industry-standard encryption to protect your personal information.',
                  ),
                  _PolicySection(
                    title: 'Third Parties',
                    body:
                    'We do not sell or share your personal data with third parties without your consent.',
                  ),
                  _PolicySection(
                    title: 'Contact Us',
                    body:
                    'For privacy concerns, contact us at privacy@robina.pk',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final name =
        _profile?['full_name'] ?? auth.fullName ?? 'User';
    final city = _profile?['city'] ?? '';
    final age = _profile?['age'];
    final networkPhoto = _profile?['profile_photo'];

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        automaticallyImplyLeading: false,
        elevation: 0,
        title: const Text('My Profile',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.white,
            )),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded,
                color: AppColors.white, size: 22),
            onPressed: _loadProfile,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
          child: CircularProgressIndicator(
              color: AppColors.primary))
          : _hasError
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.wifi_off_rounded,
                size: 44, color: AppColors.grey300),
            const SizedBox(height: 12),
            const Text('Could not load profile',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: AppColors.grey500,
                )),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _loadProfile,
              child: const Text('Retry',
                  style: TextStyle(
                      color: AppColors.primary)),
            ),
          ],
        ),
      )
          : RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadProfile,
        child: SingleChildScrollView(
          physics:
          const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [
              // ── Header ──
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    24, 28, 24, 20),
                child: Column(
                  children: [
                    Stack(
                      children: [
                        // ✅ FIX 1: No GestureDetector on photo — only camera button tappable
                        Container(
                          width: 96, height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: AppColors.primary,
                                width: 2.5),
                            color:
                            AppColors.primaryLight,
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // ✅ FIX 2: Show local file instantly
                              ClipOval(
                                child: _localPhoto != null
                                    ? Image.file(
                                  _localPhoto!,
                                  fit: BoxFit.cover,
                                )
                                    : networkPhoto != null
                                    ? Image.network(
                                  networkPhoto,
                                  fit: BoxFit
                                      .cover,
                                  errorBuilder:
                                      (_, __,
                                      ___) =>
                                  const Icon(
                                    Icons
                                        .person_rounded,
                                    size: 52,
                                    color: AppColors
                                        .primary,
                                  ),
                                )
                                    : const Icon(
                                    Icons
                                        .person_rounded,
                                    size: 52,
                                    color: AppColors
                                        .primary),
                              ),
                              // ✅ Upload progress overlay
                              if (_isUploadingPhoto)
                                ClipOval(
                                  child: Container(
                                    color: Colors.black
                                        .withOpacity(0.35),
                                    child: const Center(
                                      child: SizedBox(
                                        width: 24,
                                        height: 24,
                                        child:
                                        CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: AppColors
                                              .white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        // ✅ FIX 1: Only camera button triggers pick
                        Positioned(
                          bottom: 2, right: 2,
                          child: GestureDetector(
                            onTap: _isUploadingPhoto
                                ? null
                                : _pickAndUploadPhoto,
                            child: Container(
                              width: 28, height: 28,
                              decoration:
                              const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                  Icons
                                      .camera_alt_rounded,
                                  color: AppColors.white,
                                  size: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(name,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        )),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (city.isNotEmpty) city,
                        if (age != null) '$age years',
                      ].join(' · '),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppColors.grey500,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 38,
                      child: OutlinedButton.icon(
                        onPressed: _showEditProfile,
                        icon: const Icon(
                            Icons.edit_outlined,
                            size: 14,
                            color: AppColors.primary),
                        label: const Text(
                            'Edit Profile',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight:
                              FontWeight.w600,
                              color: AppColors.primary,
                            )),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                              color: AppColors.primary,
                              width: 1.5),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(
                                  10)),
                          padding:
                          const EdgeInsets.symmetric(
                              horizontal: 20),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Premium Banner ──
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16),
                child: GestureDetector(
                  onTap: () => Navigator.of(context)
                      .pushNamed(AppRoutes.premium),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF1A5C35),
                          Color(0xFF0D3D22)
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius:
                      BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36, height: 36,
                          decoration: BoxDecoration(
                              color: Colors.white
                                  .withOpacity(0.15),
                              shape: BoxShape.circle),
                          child: const Icon(
                              Icons
                                  .workspace_premium_rounded,
                              color: Color(0xFFD4AF37),
                              size: 20),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text('Go Premium',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight:
                                    FontWeight.w700,
                                    color: AppColors.white,
                                  )),
                              Text(
                                  'Unlock unlimited messaging & more',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11,
                                    color: Colors.white70,
                                  )),
                            ],
                          ),
                        ),
                        const Icon(
                            Icons
                                .arrow_forward_ios_rounded,
                            color: AppColors.white,
                            size: 14),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
              const Divider(
                  color: AppColors.grey100,
                  thickness: 6),
              const SizedBox(height: 8),

              // ── Account Settings ──
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(
                          left: 4, bottom: 6),
                      child: Text('Account Settings',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.grey500,
                            letterSpacing: 0.5,
                          )),
                    ),
                    _SettRow(
                      icon: Icons.lock_outline_rounded,
                      title: 'Change Password',
                      onTap: () =>
                          _showChangePassword(context),
                    ),
                    _SettRow(
                      icon: Icons.settings_outlined,
                      title: 'Settings',
                      onTap: () =>
                          Navigator.of(context).pushNamed(
                              AppRoutes.settings),
                    ),
                    _SettRow(
                      icon: Icons.privacy_tip_outlined,
                      title: 'Privacy Policy',
                      onTap: () =>
                          _showPrivacyPolicy(context),
                    ),
                    _SettRow(
                      icon: Icons.help_outline_rounded,
                      title: 'Help & Support',
                      onTap: () =>
                          Navigator.of(context).pushNamed(
                              AppRoutes.helpSupport),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),
              const Divider(color: AppColors.grey100),
              const SizedBox(height: 8),

              // ── Danger Zone ──
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(
                          left: 4, bottom: 6),
                      child: Text('Danger Zone',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.grey500,
                            letterSpacing: 0.5,
                          )),
                    ),
                    _SettRow(
                      icon:
                      Icons.delete_outline_rounded,
                      title: 'Delete My Account',
                      isDestructive: true,
                      onTap: () =>
                          _confirmDeleteAccount(context),
                    ),
                    _SettRow(
                      icon: Icons.logout_rounded,
                      title: 'Logout',
                      isDestructive: true,
                      onTap: () =>
                          _confirmLogout(context),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
  }
}

// ── PASS FIELD ────────────────────────────────────────────────
class _PassField extends StatefulWidget {
  final String label, hint;
  final TextEditingController controller;

  const _PassField({
    required this.label,
    required this.hint,
    required this.controller,
  });

  @override
  State<_PassField> createState() => _PassFieldState();
}

class _PassFieldState extends State<_PassField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.grey700,
            )),
        const SizedBox(height: 6),
        TextField(
          controller: widget.controller,
          obscureText: _obscure,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            color: AppColors.black,
          ),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: AppColors.grey400,
            ),
            contentPadding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 12),
            suffixIcon: GestureDetector(
              onTap: () =>
                  setState(() => _obscure = !_obscure),
              child: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: AppColors.grey500, size: 18,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                  color: AppColors.primary, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                  color: AppColors.primary, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

// ── POLICY SECTION ────────────────────────────────────────────
class _PolicySection extends StatelessWidget {
  final String title, body;
  const _PolicySection(
      {required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              )),
          const SizedBox(height: 4),
          Text(body,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: AppColors.grey600,
                height: 1.6,
              )),
        ],
      ),
    );
  }
}

// ── SETT ROW ──────────────────────────────────────────────────
class _SettRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  const _SettRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color =
    isDestructive ? AppColors.error : AppColors.black;
    final iconColor =
    isDestructive ? AppColors.error : AppColors.grey600;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              vertical: 13, horizontal: 4),
          child: Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Text(title,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: color,
                    )),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: isDestructive
                      ? AppColors.error.withOpacity(0.4)
                      : AppColors.grey400,
                  size: 18),
            ],
          ),
        ),
      ),
    );
  }
}