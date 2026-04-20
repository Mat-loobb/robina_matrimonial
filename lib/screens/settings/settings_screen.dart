import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../utils/api_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/auth_service.dart';
import '../../services/api_client.dart';
import '../../services/profile_service.dart';
import '../profile_setup/profile_setup_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _showOnline = true;
  bool _notifMsg = true;
  bool _notifMatch = true;
  bool _isLoadingSettings = true;
  Map<String, dynamic>? _profile;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final result = await ProfileService.getMyProfile();
    if (mounted && result['success']) {
      setState(() => _profile = result['data']);
    }
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoadingSettings = true);
    try {
      final response = await ApiClient.get(ApiConstants.privacySettings);
      if (mounted && response.statusCode == 200) {
        final data = response.data;
        setState(() {
          _showOnline = data['show_online_status'] ?? true;
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoadingSettings = false);
  }

  Future<void> _saveOnlineStatus(bool value) async {
    setState(() => _showOnline = value);
    try {
      await ApiClient.put(
        ApiConstants.privacySettings,
        data: {'show_online_status': value},
      );
    } catch (_) {
      // silent fail — toggle already changed locally
    }
  }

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
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        bool isSaving = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) => AnimatedPadding(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40, height: 4,
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const Text('Change Password', style: TextStyle(
                      fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.black,
                    )),
                    const SizedBox(height: 20),
                    _PassField(label: 'Current Password', hint: 'Enter current password', controller: currentCtrl),
                    const SizedBox(height: 14),
                    _PassField(label: 'New Password', hint: 'Enter new password', controller: newCtrl),
                    const SizedBox(height: 14),
                    _PassField(label: 'Confirm New Password', hint: 'Re-enter new password', controller: confirmCtrl),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity, height: 44,
                      child: ElevatedButton(
                        onPressed: isSaving ? null : () async {
                          if (currentCtrl.text.isEmpty) {
                            showAppSnackBar(ctx, 'Enter current password', isError: true);
                            return;
                          }
                          if (newCtrl.text.length < 8) {
                            showAppSnackBar(ctx, 'New password must be at least 8 characters', isError: true);
                            return;
                          }
                          if (newCtrl.text != confirmCtrl.text) {
                            showAppSnackBar(ctx, 'Passwords do not match', isError: true);
                            return;
                          }
                          setSheetState(() => isSaving = true);
                          try {
                            final response = await ApiClient.post(
                              ApiConstants.changePassword,
                              data: {
                                'current_password': currentCtrl.text,
                                'new_password': newCtrl.text,
                              },
                            );
                            if (!mounted) return;
                            setSheetState(() => isSaving = false);
                            if (response.statusCode == 200 || response.data['success'] == true) {
                              Navigator.pop(sheetCtx);
                              showAppSnackBar(context, 'Password updated!');
                            } else {
                              showAppSnackBar(ctx, response.data['detail'] ?? 'Failed to update', isError: true);
                            }
                          } catch (e) {
                            if (!mounted) return;
                            setSheetState(() => isSaving = false);
                            String errMsg = 'Failed to update password';
                            try {
                              final err = e as dynamic;
                              errMsg = err.response?.data['detail'] ?? errMsg;
                            } catch (_) {}
                            showAppSnackBar(ctx, errMsg, isError: true);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary, elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: isSaving
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                            : const Text('Update Password', style: TextStyle(
                          fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Settings', style: TextStyle(
          fontFamily: 'Inter', fontSize: 17,
          fontWeight: FontWeight.w600, color: AppColors.white,
        )),
        centerTitle: true,
      ),
      body: _isLoadingSettings
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SizedBox(height: 8),

            _SettingsCard(children: [
              _NavRow(
                icon: Icons.lock_outline_rounded,
                label: 'Change Password',
                onTap: () => _showChangePassword(context),
              ),
              _NavRow(
                icon: Icons.edit_outlined,
                label: 'Edit Profile',
                onTap: _showEditProfile,
                showDivider: false,
              ),
            ]),

            const SizedBox(height: 14),

            _SettingsCard(children: [
              _TogRow(
                icon: Icons.circle_outlined,
                label: 'Show Online Status',
                value: _showOnline,
                onChanged: _saveOnlineStatus,
              ),
              _TogRow(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Message Notifications',
                value: _notifMsg,
                onChanged: (v) => setState(() => _notifMsg = v),
              ),
              _TogRow(
                icon: Icons.favorite_border_rounded,
                label: 'Match Notifications',
                value: _notifMatch,
                onChanged: (v) => setState(() => _notifMatch = v),
                showDivider: false,
              ),
            ]),

            const SizedBox(height: 14),

            _SettingsCard(children: [
              _NavRow(
                icon: Icons.help_outline_rounded,
                label: 'Help & Support',
                onTap: () => Navigator.of(context).pushNamed(AppRoutes.helpSupport),
              ),
              _NavRow(
                icon: Icons.privacy_tip_outlined,
                label: 'Privacy Policy',
                onTap: () => Navigator.of(context).pushNamed(AppRoutes.privacyPolicy),
              ),
              _NavRow(
                icon: Icons.info_outline_rounded,
                label: 'App Version',
                trailing: AppConstants.appVersion,
                onTap: () {},
                showChevron: false,
                showDivider: false,
              ),
            ]),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(children: children),
    );
  }
}

class _NavRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailing;
  final VoidCallback onTap;
  final bool showChevron;
  final bool showDivider;

  const _NavRow({
    required this.icon, required this.label, required this.onTap,
    this.trailing, this.showChevron = true, this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, color: AppColors.primary, size: 18),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text(label, style: const TextStyle(
                  fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.black,
                ))),
                if (trailing != null) ...[
                  Text(trailing!, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey500)),
                  const SizedBox(width: 4),
                ],
                if (showChevron) const Icon(Icons.chevron_right_rounded, color: AppColors.grey400, size: 20),
              ],
            ),
          ),
        ),
        if (showDivider) const Divider(height: 1, indent: 66, color: AppColors.grey100),
      ],
    );
  }
}

class _TogRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool showDivider;

  const _TogRow({
    required this.icon, required this.label,
    required this.value, required this.onChanged,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: value ? AppColors.primaryLight : AppColors.grey100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: value ? AppColors.primary : AppColors.grey400, size: 18),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(label, style: const TextStyle(
                fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.black,
              ))),
              Switch.adaptive(
                value: value,
                onChanged: onChanged,
                activeColor: AppColors.primary,
                activeTrackColor: AppColors.primary.withOpacity(0.3),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, indent: 66, color: AppColors.grey100),
      ],
    );
  }
}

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
        Text(widget.label, style: const TextStyle(
          fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.grey700,
        )),
        const SizedBox(height: 6),
        TextField(
          controller: widget.controller,
          obscureText: _obscure,
          style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey400),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            suffixIcon: GestureDetector(
              onTap: () => setState(() => _obscure = !_obscure),
              child: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: AppColors.grey500, size: 18),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.primary, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}
