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

  @override
  void initState() {
    super.initState();
    _loadSettings();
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

  // ✅ Edit Profile — name + photo dono
  void _showEditProfile() {
    final nameCtrl = TextEditingController();
    String? currentPhotoUrl;
    File? localPhoto;
    bool isUploadingPhoto = false;

    // Load current profile
    ApiClient.get('/profile/me').then((response) {
      if (mounted && response.data != null) {
        nameCtrl.text = response.data['full_name'] ?? '';
        currentPhotoUrl = response.data['profile_photo'];
      }
    }).catchError((_) {});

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
          builder: (ctx, setSheet) {

            Future<void> pickPhoto() async {
              try {
                final picker = ImagePicker();
                final picked = await picker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 80,
                );
                if (picked == null) return;

                final file = File(picked.path);
                setSheet(() {
                  localPhoto = file;
                  isUploadingPhoto = true;
                });

                final result = await ProfileService.uploadPhoto(file);
                if (result['success']) {
                  final profileResult = await ProfileService.getMyProfile();
                  if (profileResult['success']) {
                    currentPhotoUrl = profileResult['data']['profile_photo'];
                  }
                }
                setSheet(() => isUploadingPhoto = false);
              } catch (_) {
                setSheet(() { localPhoto = null; isUploadingPhoto = false; });
              }
            }

            return AnimatedPadding(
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
                      const Text('Edit Profile', style: TextStyle(
                        fontFamily: 'Inter', fontSize: 16,
                        fontWeight: FontWeight.w700, color: AppColors.black,
                      )),
                      const SizedBox(height: 20),

                      // ✅ Photo + Name
                      Center(
                        child: Stack(
                          children: [
                            Container(
                              width: 88, height: 88,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.primary, width: 2.5),
                                color: AppColors.primaryLight,
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ClipOval(
                                    child: localPhoto != null
                                        ? Image.file(localPhoto!, fit: BoxFit.cover)
                                        : currentPhotoUrl != null
                                        ? Image.network(currentPhotoUrl!, fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(
                                            Icons.person_rounded, size: 48, color: AppColors.primary))
                                        : const Icon(Icons.person_rounded, size: 48, color: AppColors.primary),
                                  ),
                                  if (isUploadingPhoto)
                                    ClipOval(
                                      child: Container(
                                        color: Colors.black.withOpacity(0.35),
                                        child: const Center(
                                          child: SizedBox(width: 24, height: 24,
                                              child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.white)),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Positioned(
                              bottom: 2, right: 2,
                              child: GestureDetector(
                                onTap: isUploadingPhoto ? null : pickPhoto,
                                child: Container(
                                  width: 28, height: 28,
                                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                                  child: const Icon(Icons.camera_alt_rounded, color: AppColors.white, size: 14),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text('Tap camera to change photo', style: TextStyle(
                          fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500,
                        )),
                      ),
                      const SizedBox(height: 16),

                      const Text('Full Name', style: TextStyle(
                        fontFamily: 'Inter', fontSize: 12,
                        fontWeight: FontWeight.w600, color: AppColors.grey700,
                      )),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameCtrl,
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
                        decoration: InputDecoration(
                          hintText: 'Enter your name',
                          hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey400),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity, height: 44,
                        child: ElevatedButton(
                          onPressed: isSaving ? null : () async {
                            final name = nameCtrl.text.trim();
                            if (name.isEmpty) {
                              showAppSnackBar(ctx, 'Name cannot be empty', isError: true);
                              return;
                            }
                            setSheet(() => isSaving = true);
                            final result = await ProfileService.updateBasicInfo(name);
                            if (!mounted) return;
                            setSheet(() => isSaving = false);
                            if (result['success']) {
                              Navigator.pop(sheetCtx);
                              showAppSnackBar(context, 'Profile updated!');
                            } else {
                              showAppSnackBar(ctx, result['message'] ?? 'Update failed', isError: true);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary, elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: isSaving
                              ? const SizedBox(width: 20, height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                              : const Text('Save Changes', style: TextStyle(
                            fontFamily: 'Inter', fontSize: 14,
                            fontWeight: FontWeight.w600, color: AppColors.white,
                          )),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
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
                onTap: () => Navigator.of(context).pushNamed(AppRoutes.changePassword),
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

// ── Card ──────────────────────────────────────────────────────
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

// ── Nav Row ───────────────────────────────────────────────────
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

// ✅ Toggle Row — proper size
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
              // ✅ Proper toggle size
              Switch.adaptive(
                value: value,
                onChanged: onChanged,
                activeColor: AppColors.primary,
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, indent: 66, color: AppColors.grey100),
      ],
    );
  }
}

// ─── CHANGE PASSWORD ──────────────────────────────────────────
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _curCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _conCtrl = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _curCtrl.dispose(); _newCtrl.dispose(); _conCtrl.dispose();
    super.dispose();
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    final result = await AuthService.changePassword(
      currentPassword: _curCtrl.text, newPassword: _newCtrl.text,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (result['success']) {
      showAppSnackBar(context, 'Password changed successfully!');
      Navigator.of(context).pop();
    } else {
      showAppSnackBar(context, result['message'] ?? 'Failed to change password', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: const CustomAppBar(title: 'Change Password'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 16),
                    SizedBox(width: 8),
                    Expanded(child: Text('Password must be at least 8 characters',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.primary))),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              CustomTextField(label: 'Current Password', hint: 'Enter current password',
                  controller: _curCtrl, isPassword: true,
                  validator: (v) => v == null || v.isEmpty ? 'Required' : null),
              const SizedBox(height: 14),
              CustomTextField(label: 'New Password', hint: 'Enter new password',
                  controller: _newCtrl, isPassword: true,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (v.length < 8) return 'At least 8 characters';
                    return null;
                  }),
              const SizedBox(height: 14),
              CustomTextField(label: 'Confirm New Password', hint: 'Re-enter new password',
                  controller: _conCtrl, isPassword: true,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (v != _newCtrl.text) return 'Passwords do not match';
                    return null;
                  }),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity, height: 46,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor: AppColors.primary.withOpacity(0.7),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _isLoading
                      ? const SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                      : const Text('Update Password', style: TextStyle(
                      fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── PRIVACY POLICY ───────────────────────────────────────────
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: const CustomAppBar(title: 'Privacy Policy'),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Privacy Policy', style: TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primary)),
            SizedBox(height: 4),
            Text('Last updated: March 2025', style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500)),
            SizedBox(height: 20),
            _PolicyItem(title: '1. Data We Collect', body: 'We collect name, email, phone number, profile photos, and personal preferences you provide during registration and profile setup.'),
            _PolicyItem(title: '2. How We Use Your Data', body: 'Your data is used to show relevant matches, enable communication between users, and improve our AI matching algorithm.'),
            _PolicyItem(title: '3. Data Security', body: 'We implement industry-standard encryption and security measures to protect your personal information at all times.'),
            _PolicyItem(title: '4. Third Parties', body: 'We do not sell or share your personal data with third parties without your explicit consent.'),
            _PolicyItem(title: '5. Your Rights', body: 'You can request deletion of your account at any time from Profile → Account Settings → Delete My Account.'),
            _PolicyItem(title: '6. Contact Us', body: 'For privacy concerns, contact us at privacy@robina.pk or WhatsApp: +92-300-ROBINA'),
            SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _PolicyItem extends StatelessWidget {
  final String title, body;
  const _PolicyItem({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.black)),
          const SizedBox(height: 5),
          Text(body, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey600, height: 1.6)),
          const SizedBox(height: 4),
          const Divider(color: AppColors.grey100),
        ],
      ),
    );
  }
}

// ─── HELP & SUPPORT ───────────────────────────────────────────
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_BotMsg> _msgs = [
    _BotMsg(text: "Assalamu Alaikum! I'm Robina Support. How can I help you today?", isBot: true),
  ];
  final List<String> _quick = ['Update my profile', 'How matching works', 'Upgrade to Premium', 'Delete my account', 'Contact support'];
  bool _showQuick = true;

  void _send(String text) async {
    if (text.trim().isEmpty) return;
    setState(() { _msgs.add(_BotMsg(text: text, isBot: false)); _ctrl.clear(); _showQuick = false; });
    _scrollToBottom();
    await Future.delayed(const Duration(milliseconds: 700));
    if (mounted) { setState(() => _msgs.add(_BotMsg(text: _reply(text), isBot: true))); _scrollToBottom(); }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    });
  }

  String _reply(String input) {
    final l = input.toLowerCase();
    if (l.contains('profile') || l.contains('update')) return 'Go to Profile tab → Edit Profile to update your name, photo and tagline.';
    if (l.contains('match')) return 'Our AI analyzes your preferences and finds the most compatible profiles for you!';
    if (l.contains('premium') || l.contains('upgrade')) return 'Go to Profile → Go Premium to see our subscription plans and unlock unlimited messaging.';
    if (l.contains('delete') || l.contains('account')) return 'Go to Profile → Account Settings → Delete My Account. This action is permanent.';
    if (l.contains('contact') || l.contains('support') || l.contains('human')) return 'You can reach us at:\n📧 support@robina.pk\n📱 WhatsApp: +92-300-ROBINA\n\nWe typically respond within 24 hours.';
    return 'I am not sure about that. Please email support@robina.pk and our team will assist you shortly.';
  }

  @override
  void dispose() { _ctrl.dispose(); _scroll.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: AppColors.primary, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.white, size: 20), onPressed: () => Navigator.of(context).pop()),
        title: Row(children: [
          Container(width: 34, height: 34, decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
              child: const Icon(Icons.support_agent_rounded, color: AppColors.white, size: 18)),
          const SizedBox(width: 10),
          const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Support Bot', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white)),
            Row(children: [CircleAvatar(radius: 3, backgroundColor: Color(0xFF4CAF50)), SizedBox(width: 4),
              Text('Online', style: TextStyle(fontFamily: 'Inter', fontSize: 10, color: Colors.white70))]),
          ]),
        ]),
      ),
      body: Column(children: [
        Expanded(child: ListView.builder(controller: _scroll, padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            itemCount: _msgs.length, itemBuilder: (_, i) => _BotBubble(msg: _msgs[i]))),
        if (_showQuick) Container(height: 42, margin: const EdgeInsets.only(bottom: 6),
            child: ListView.separated(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _quick.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => GestureDetector(onTap: () => _send(_quick[i]),
                    child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(color: AppColors.white, border: Border.all(color: AppColors.primary, width: 1.5), borderRadius: BorderRadius.circular(20)),
                        child: Text(_quick[i], style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w500)))))),
        Container(
          padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).padding.bottom + 8),
          decoration: const BoxDecoration(color: AppColors.white, border: Border(top: BorderSide(color: AppColors.grey200))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: TextField(controller: _ctrl, onSubmitted: _send, maxLines: 3, minLines: 1,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
                decoration: InputDecoration(hintText: 'Type your question...',
                    hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey400),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.grey200, width: 1.5)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.grey200, width: 1.5)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                    filled: true, fillColor: const Color(0xFFF5F5F5)))),
            const SizedBox(width: 8),
            GestureDetector(onTap: () => _send(_ctrl.text),
                child: Container(width: 40, height: 40, decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                    child: const Icon(Icons.send_rounded, color: AppColors.white, size: 17))),
          ]),
        ),
      ]),
    );
  }
}

class _BotMsg { final String text; final bool isBot; _BotMsg({required this.text, required this.isBot}); }

class _BotBubble extends StatelessWidget {
  final _BotMsg msg;
  const _BotBubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: msg.isBot ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: msg.isBot ? AppColors.white : AppColors.primary,
          borderRadius: BorderRadius.only(topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(msg.isBot ? 4 : 16), bottomRight: Radius.circular(msg.isBot ? 16 : 4)),
          border: msg.isBot ? Border.all(color: AppColors.grey200) : null,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4)],
        ),
        child: Text(msg.text, style: TextStyle(fontFamily: 'Inter', fontSize: 13,
            color: msg.isBot ? AppColors.black : AppColors.white, height: 1.5)),
      ),
    );
  }
}