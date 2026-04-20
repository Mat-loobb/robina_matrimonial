import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/interest_service.dart';
import '../../services/profile_service.dart';

// ─── USER DETAIL ──────────────────────────────────────────────
class UserDetailScreen extends StatefulWidget {
  final String userId;
  final String name;
  final int age;
  final String city;
  final int matchScore;

  const UserDetailScreen({
    super.key,
    this.userId = '',
    this.name = 'User',
    this.age = 0,
    this.city = '',
    this.matchScore = 0,
  });

  @override
  State<UserDetailScreen> createState() =>
      _UserDetailScreenState();
}

class _UserDetailScreenState extends State<UserDetailScreen> {
  Map<String, dynamic>? _fullProfile;
  bool _isLoading = false;
  bool _interestSent = false;
  bool _interestLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.userId.isNotEmpty) {
      _loadFullProfile();
    }
  }

  Future<void> _loadFullProfile() async {
    setState(() => _isLoading = true);
    final result = await ProfileService.getUserProfile(widget.userId);
    if (!mounted) return;
    if (result['success']) {
      setState(() {
        _fullProfile = result['data'];
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _sendInterest() async {
    if (widget.userId.isEmpty || _interestSent) return;
    setState(() => _interestLoading = true);

    final result = await InterestService.sendInterest(widget.userId);

    if (!mounted) return;
    setState(() => _interestLoading = false);

    if (result['success']) {
      setState(() => _interestSent = true);
      showAppSnackBar(context, 'Interest sent to ${widget.name}!');
    } else {
      showAppSnackBar(
        context,
        result['message'] ?? 'Failed to send interest',
        isError: true,
      );
    }
  }

  String get _displayName => _fullProfile?['full_name'] ?? widget.name;
  int get _displayAge => _fullProfile?['age'] ?? widget.age;
  String get _displayCity => _fullProfile?['city'] ?? widget.city;
  int get _displayScore => widget.matchScore;

  Color _avatarColor() {
    const colors = [
      Color(0xFF1B5E20), Color(0xFF2E7D32),
      Color(0xFF1565C0), Color(0xFF6A1B9A),
      Color(0xFF4527A0), Color(0xFFAD1457),
    ];
    return colors[_displayName.length % colors.length];
  }

  String _initials() {
    final parts = _displayName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts[0].isNotEmpty ? parts[0][0].toUpperCase() : '?';
  }

  String _safeStr(String key, {String fallback = '-'}) {
    final val = _fullProfile?[key];
    if (val == null || val.toString().isEmpty) return fallback;
    return val.toString();
  }

  @override
  Widget build(BuildContext context) {
    final photoUrl = _fullProfile?['profile_photo'];
    final firstName = _displayName.split(' ').first;

    // ✅ NEW
    final userCode = _fullProfile?['user_code'] ?? '';

    final verStatus = _fullProfile?['verification_status'] ?? 'none';

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: CustomAppBar(title: firstName),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 80),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Photo / Avatar Header ──
                Stack(
                  children: [
                    AppNetworkImage(
                      url: photoUrl,
                      width: double.infinity,
                      height: 200,
                      errorWidget: Container(
                        width: double.infinity,
                        height: 200,
                        color: _avatarColor().withValues(alpha: 0.12),
                        child: _avatarWidget(),
                      ),
                    ),
                    Positioned(
                      top: 10, left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$_displayScore% Match',
                          style: const TextStyle(
                            fontFamily: 'Inter', fontSize: 11,
                            fontWeight: FontWeight.w700, color: AppColors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                if (_isLoading)
                  const LinearProgressIndicator(
                    color: AppColors.primary,
                    backgroundColor: AppColors.primaryLight,
                    minHeight: 2,
                  ),

                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Column(
                          children: [
                            // ✅ NEW — Name + Blue tick + Yellow tick
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(_displayName,
                                    style: const TextStyle(
                                      fontFamily: 'Inter', fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    )),
                                if (verStatus == 'verified') ...[
                                  const SizedBox(width: 4),
                                  const Icon(Icons.verified,
                                      color: Colors.blue, size: 18),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _displayAge > 0 ? '$_displayAge years old' : '',
                              style: const TextStyle(
                                fontFamily: 'Inter', fontSize: 13,
                                color: AppColors.grey600,
                              ),
                            ),
                            // ✅ NEW — User Code
                            if (userCode.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color: AppColors.primary.withValues(alpha: 0.3)),
                                ),
                                child: Text(userCode,
                                    style: const TextStyle(
                                        fontFamily: 'Inter', fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary)),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      _InfoSection(
                        title: 'Personal Information',
                        rows: [
                          if (_displayAge > 0)
                            _InfoRow(label: 'Age', value: '$_displayAge years'),
                          _InfoRow(label: 'Marital Status', value: _safeStr('marital_status')),
                          _InfoRow(label: 'Caste', value: _safeStr('caste')),
                          _InfoRow(label: 'Mother Tongue', value: _safeStr('mother_tongue')),
                          if (_fullProfile?['height_cm'] != null)
                            _InfoRow(label: 'Height', value: '${_fullProfile!['height_cm']} cm'),
                        ],
                      ),
                      const SizedBox(height: 16),

                      _InfoSection(
                        title: 'Residence',
                        rows: [
                          if (_displayCity.isNotEmpty)
                            _InfoRow(label: 'City', value: _displayCity),
                          _InfoRow(label: 'Country', value: _safeStr('country')),
                          _InfoRow(label: 'House Type', value: _safeStr('house_ownership')),
                        ],
                      ),
                      const SizedBox(height: 16),

                      _InfoSection(
                        title: 'Religion & Family',
                        rows: [
                          _InfoRow(label: 'Religion', value: _safeStr('religion', fallback: 'Islam')),
                          _InfoRow(label: 'Sect', value: _safeStr('sect')),
                          _InfoRow(label: 'Family Status', value: _safeStr('family_status')),
                          _InfoRow(label: 'Family Values', value: _safeStr('family_values')),
                        ],
                      ),
                      const SizedBox(height: 16),

                      _InfoSection(
                        title: 'Education & Career',
                        rows: [
                          _InfoRow(label: 'Education', value: _safeStr('education')),
                          _InfoRow(label: 'Profession', value: _safeStr('profession')),
                          _InfoRow(label: 'Employment', value: _safeStr('employment_status')),
                        ],
                      ),
                      const SizedBox(height: 16),

                      _InfoSection(
                        title: 'Lifestyle',
                        rows: [
                          _InfoRow(label: 'Dietary', value: _safeStr('dietary_preference')),
                          _InfoRow(label: 'Exercise', value: _safeStr('exercise_habits')),
                          _InfoRow(label: 'Smoking', value: _safeStr('smoking')),
                          _InfoRow(label: 'Living Style', value: _safeStr('living_style')),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Bottom Buttons ──
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                  16, 10, 16,
                  MediaQuery.of(context).padding.bottom + 10),
              decoration: BoxDecoration(
                color: AppColors.white,
                border: const Border(top: BorderSide(color: AppColors.grey200)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, -2)),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.of(context).pushNamed(
                          AppRoutes.chat,
                          arguments: {
                            'name': _displayName,
                            'userId': widget.userId,
                            'photoUrl': _fullProfile?['profile_photo'] ?? '',
                            'conversationId': '',
                            'lastSeen': '',
                            'userCode': userCode,
                          },
                        ),
                        icon: const Icon(Icons.chat_bubble_outline_rounded,
                            size: 15, color: AppColors.white),
                        label: const Text('Message', style: TextStyle(
                          fontFamily: 'Inter', fontSize: 13,
                          fontWeight: FontWeight.w600, color: AppColors.white,
                        )),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: _interestLoading
                          ? const Center(
                        child: SizedBox(
                          width: 22, height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.primary),
                        ),
                      )
                          : OutlinedButton.icon(
                        onPressed: _interestSent ? null : _sendInterest,
                        icon: Icon(
                          _interestSent
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 15, color: AppColors.primary,
                        ),
                        label: Text(
                          _interestSent ? 'Sent ✓' : 'Send Interest',
                          style: const TextStyle(
                            fontFamily: 'Inter', fontSize: 13,
                            fontWeight: FontWeight.w600, color: AppColors.primary,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _interestSent
                              ? AppColors.primaryLight
                              : AppColors.white,
                          side: const BorderSide(
                              color: AppColors.primary, width: 1.5),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarWidget() {
    return Center(
      child: Container(
        width: 90, height: 90,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _avatarColor(),
        ),
        child: Center(
          child: Text(_initials(),
              style: const TextStyle(
                fontFamily: 'Inter', fontSize: 32,
                fontWeight: FontWeight.w700, color: Colors.white,
              )),
        ),
      ),
    );
  }
}

// ── INFO SECTION ──────────────────────────────────────────────
class _InfoSection extends StatelessWidget {
  final String title;
  final List<_InfoRow> rows;

  const _InfoSection({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final validRows = rows
        .where((r) => r.value != '-' && r.value.isNotEmpty)
        .toList();

    if (validRows.isEmpty) return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(
          fontFamily: 'Inter', fontSize: 14,
          fontWeight: FontWeight.w700, color: AppColors.primary,
        )),
        const SizedBox(height: 8),
        ...validRows.map((r) => Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(r.label, style: const TextStyle(
                  fontFamily: 'Inter', fontSize: 12, color: AppColors.grey600,
                )),
              ),
              Expanded(
                flex: 3,
                child: Text(r.value,
                    style: const TextStyle(
                      fontFamily: 'Inter', fontSize: 12,
                      fontWeight: FontWeight.w500, color: AppColors.primary,
                    ),
                    textAlign: TextAlign.end),
              ),
            ],
          ),
        )),
        const Divider(color: AppColors.grey100, height: 16),
      ],
    );
  }
}

class _InfoRow {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});
}