import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/api_client.dart';

class VerificationScreen extends StatefulWidget {
  final Map<String, dynamic> profile;
  final VoidCallback onRefresh;

  const VerificationScreen({
    super.key,
    required this.profile,
    required this.onRefresh,
  });

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  bool _isUploading = false;
  bool _isLoadingStatus = true;
  late Map<String, dynamic> _profile;
  int _secondsLeft = 0;
  bool _timerRunning = false;

  @override
  void initState() {
    super.initState();
    _profile = Map<String, dynamic>.from(widget.profile);
    _loadFreshStatus();
  }

  // ✅ FIX — statusCode check + proper setState
  Future<void> _loadFreshStatus() async {
    if (!mounted) return;
    setState(() => _isLoadingStatus = true);
    try {
      final response = await ApiClient.get('/profile/verification-status');
      if (!mounted) return;
      if (response.statusCode == 200 && response.data != null) {
        final freshStatus = (response.data['verification_status'] ?? 'none')
            .toString().toLowerCase();
        setState(() {
          _profile['verification_status'] = freshStatus;
          _isLoadingStatus = false;
        });
        if (freshStatus == 'pending' && !_timerRunning) {
          _startCountdown(300);
        }
      } else {
        setState(() => _isLoadingStatus = false);
      }
    } catch (e) {
      debugPrint('LOAD STATUS ERROR: $e');
      if (mounted) setState(() => _isLoadingStatus = false);
    }
  }

  void _startCountdown(int seconds) {
    if (_timerRunning) return;
    setState(() {
      _secondsLeft = seconds;
      _timerRunning = true;
    });
    _tick();
  }

  // ✅ FIX — await _refreshStatus
  void _tick() async {
    if (!mounted || _secondsLeft <= 0) {
      if (mounted) {
        setState(() {
          _timerRunning = false;
          _secondsLeft = 0;
        });
        await _refreshStatus();
      }
      return;
    }
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    setState(() => _secondsLeft--);
    _tick();
  }

  String get _timerText {
    final m = _secondsLeft ~/ 60;
    final s = _secondsLeft % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  // ✅ FIX — statusCode check + snackbar on error
  Future<void> _refreshStatus() async {
    if (!mounted) return;
    try {
      final response = await ApiClient.get('/profile/verification-status');
      if (!mounted) return;
      if (response.statusCode == 200 && response.data != null) {
        final freshStatus = (response.data['verification_status'] ?? 'none')
            .toString().toLowerCase();
        setState(() {
          _profile['verification_status'] = freshStatus;
          _timerRunning = false;
          _secondsLeft = 0;
        });
        widget.onRefresh();
      } else {
        if (mounted) showAppSnackBar(context, 'Could not check status. Try again.', isError: true);
      }
    } catch (e) {
      debugPrint('REFRESH STATUS ERROR: $e');
      if (mounted) showAppSnackBar(context, 'Could not check status. Try again.', isError: true);
    }
  }

  String get _verStatus =>
      (_profile['verification_status'] ?? 'none').toString().toLowerCase();

  Color _verColor() {
    switch (_verStatus) {
      case 'verified': return Colors.green;
      case 'pending': return Colors.orange;
      case 'rejected': return Colors.red;
      default: return AppColors.grey400;
    }
  }

  IconData _verIcon() {
    switch (_verStatus) {
      case 'verified': return Icons.check_circle_rounded;
      case 'pending': return Icons.hourglass_top_rounded;
      case 'rejected': return Icons.cancel_rounded;
      default: return Icons.radio_button_unchecked;
    }
  }

  String _verLabel() {
    switch (_verStatus) {
      case 'verified': return 'Identity Verified ✓';
      case 'pending': return 'Verification Pending ⏳';
      case 'rejected': return 'Verification Failed — Try Again';
      default: return 'Not Verified';
    }
  }

  void _showVerStatusPopup() {
    if (_verStatus == 'none') return;

    String title;
    String message;
    IconData icon;
    Color color;

    switch (_verStatus) {
      case 'verified':
        title = 'Identity Verified ✅';
        message = 'Your identity has been successfully verified. Your credentials matched our records.';
        icon = Icons.verified_user_rounded;
        color = Colors.green;
        break;
      case 'pending':
        title = 'Verification Under Review';
        message = 'Your verification request is under review. It will complete within 5 minutes.';
        icon = Icons.hourglass_top_rounded;
        color = Colors.orange;
        break;
      case 'rejected':
        title = 'Verification Failed';
        message = 'Your credentials do not match. Please make sure your CNIC Date of Birth and Gender (M/F) match your profile and try again.';
        icon = Icons.cancel_rounded;
        color = Colors.red;
        break;
      default:
        return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(24, 20, 24, MediaQuery.of(context).padding.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
            Container(
              width: 64, height: 64,
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 17,
                    fontWeight: FontWeight.w700, color: AppColors.black)),
            const SizedBox(height: 10),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13,
                    color: AppColors.grey600, height: 1.6)),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity, height: 48,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: color, elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Got it',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 14,
                        fontWeight: FontWeight.w600, color: AppColors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCnic(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85);
      if (picked == null || !mounted) return;
      _showCnicPreview(File(picked.path));
    } catch (_) {
      if (mounted) showAppSnackBar(context, 'Error picking image', isError: true);
    }
  }

  void _showCnicPreview(File file) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).padding.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
            const Text('Review CNIC Photo',
                style: TextStyle(fontFamily: 'Inter', fontSize: 16,
                    fontWeight: FontWeight.w700, color: AppColors.black)),
            const SizedBox(height: 6),
            const Text(
              'Make sure Date of Birth and Gender (M/F) are clearly visible',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey500),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(file, height: 200, width: double.infinity, fit: BoxFit.cover),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity, height: 48,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _uploadCnic(file);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary, elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Submit Verification',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 14,
                        fontWeight: FontWeight.w600, color: AppColors.white)),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Retake Photo',
                  style: TextStyle(color: AppColors.grey600, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadCnic(File file) async {
    setState(() => _isUploading = true);
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          file.path,
          filename: 'cnic_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      });
      await ApiClient.uploadFile('/profile/verify-identity', formData);
      if (mounted) {
        setState(() {
          _profile['verification_status'] = 'pending';
          _isUploading = false;
        });
        widget.onRefresh();
        _startCountdown(300);

        showModalBottomSheet(
          context: context,
          backgroundColor: AppColors.white,
          isScrollControlled: true,
          useSafeArea: true,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          builder: (_) => Padding(
            padding: EdgeInsets.fromLTRB(24, 20, 24, MediaQuery.of(context).padding.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 40, height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
                Container(
                  width: 64, height: 64,
                  decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.hourglass_top_rounded, color: Colors.orange, size: 32),
                ),
                const SizedBox(height: 16),
                const Text('Submission Successful! 🎉',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 17,
                        fontWeight: FontWeight.w700, color: AppColors.black)),
                const SizedBox(height: 10),
                const Text(
                  'Your CNIC has been submitted. Verification will complete within 5 minutes.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Inter', fontSize: 13,
                      color: AppColors.grey600, height: 1.6),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity, height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange, elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Got it',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 14,
                            fontWeight: FontWeight.w600, color: AppColors.white)),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploading = false);
        showAppSnackBar(context, 'Upload failed. Try again.', isError: true);
      }
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).padding.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
            const Text('Upload CNIC Photo',
                style: TextStyle(fontFamily: 'Inter', fontSize: 16,
                    fontWeight: FontWeight.w700, color: AppColors.black)),
            const SizedBox(height: 6),
            const Text(
              'Pakistan CNIC mein "Date of Birth" aur "M" (Male) ya "F" (Female) clearly visible honi chahiye',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Inter', fontSize: 12,
                  color: AppColors.grey500, height: 1.5),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity, height: 48,
              child: ElevatedButton.icon(
                onPressed: () { Navigator.pop(context); _pickCnic(ImageSource.camera); },
                icon: const Icon(Icons.camera_alt_rounded, color: AppColors.white, size: 20),
                label: const Text('Take Photo',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 14,
                        fontWeight: FontWeight.w600, color: AppColors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary, elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity, height: 48,
              child: OutlinedButton.icon(
                onPressed: () { Navigator.pop(context); _pickCnic(ImageSource.gallery); },
                icon: const Icon(Icons.image_rounded, color: AppColors.primary, size: 20),
                label: const Text('Choose from Gallery',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 14,
                        fontWeight: FontWeight.w600, color: AppColors.primary)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.primary, width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: const Text('Get Verified',
            style: TextStyle(fontFamily: 'Inter', fontSize: 17,
                fontWeight: FontWeight.w700, color: AppColors.white)),
        centerTitle: true,
        iconTheme: const IconThemeData(color: AppColors.white),
      ),
      body: _isLoadingStatus
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primary.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        shape: BoxShape.circle),
                    child: const Icon(Icons.verified_rounded, color: AppColors.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Blue Tick Verification',
                            style: TextStyle(fontFamily: 'Inter', fontSize: 14,
                                fontWeight: FontWeight.w700, color: AppColors.primary)),
                        SizedBox(height: 3),
                        Text(
                          'Verify your identity with CNIC to get your Blue Tick badge',
                          style: TextStyle(fontFamily: 'Inter', fontSize: 12,
                              color: AppColors.grey600, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            _buildStepCard(
              title: 'Verify Your Identity',
              subtitle: 'Upload your Pakistan CNIC',
              isCompleted: _verStatus == 'verified',
              statusWidget: GestureDetector(
                onTap: _verStatus != 'none' ? _showVerStatusPopup : null,
                child: Row(
                  children: [
                    Icon(_verIcon(), color: _verColor(), size: 16),
                    const SizedBox(width: 6),
                    Text(_verLabel(),
                        style: TextStyle(fontFamily: 'Inter', fontSize: 12,
                            color: _verColor(), fontWeight: FontWeight.w600)),
                    if (_verStatus != 'none') ...[
                      const SizedBox(width: 4),
                      Icon(Icons.info_outline_rounded, color: _verColor(), size: 14),
                    ],
                  ],
                ),
              ),
              actionWidget: _verStatus == 'verified'
                  ? null
                  : _verStatus == 'pending'
                  ? Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.orange.withOpacity(0.3)),
                    ),
                    child: Column(
                      children: [
                        const Row(children: [
                          Icon(Icons.access_time_rounded, color: Colors.orange, size: 16),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Your request is being processed...',
                              style: TextStyle(fontFamily: 'Inter', fontSize: 12,
                                  color: Colors.orange, height: 1.4),
                            ),
                          ),
                        ]),
                        if (_timerRunning) ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.timer_outlined, color: Colors.orange, size: 16),
                              const SizedBox(width: 6),
                              Text(
                                'Auto-check in $_timerText',
                                style: const TextStyle(
                                  fontFamily: 'Inter', fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.orange,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity, height: 42,
                    child: OutlinedButton.icon(
                      onPressed: _refreshStatus,
                      icon: const Icon(Icons.refresh_rounded, color: AppColors.primary, size: 16),
                      label: const Text('Check Status Now',
                          style: TextStyle(fontFamily: 'Inter', fontSize: 13,
                              fontWeight: FontWeight.w600, color: AppColors.primary)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.primary, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              )
                  : Column(
                children: [
                  if (_verStatus == 'rejected') ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.withOpacity(0.3)),
                      ),
                      child: const Text(
                        'Verification Failed. Your CNIC Date of Birth or Gender (M/F) did not match your profile. Please try again.',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 12,
                            color: Colors.red, height: 1.5),
                      ),
                    ),
                  ],
                  _isUploading
                      ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(
                          color: AppColors.primary, strokeWidth: 2),
                    ),
                  )
                      : SizedBox(
                    width: double.infinity, height: 44,
                    child: ElevatedButton.icon(
                      onPressed: _showImageSourceSheet,
                      icon: const Icon(Icons.badge_outlined,
                          color: AppColors.white, size: 18),
                      label: Text(
                          _verStatus == 'rejected' ? 'Try Again' : 'Verify Identity',
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 13,
                              fontWeight: FontWeight.w600, color: AppColors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFFC107), elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            if (_verStatus == 'verified')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(color: Colors.blue.withOpacity(0.3),
                        blurRadius: 12, offset: const Offset(0, 4)),
                  ],
                ),
                child: const Row(
                  children: [
                    Icon(Icons.verified, color: Colors.white, size: 36),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Congratulations! 🎉',
                              style: TextStyle(fontFamily: 'Inter', fontSize: 15,
                                  fontWeight: FontWeight.w800, color: Colors.white)),
                          SizedBox(height: 4),
                          Text(
                            'You have earned the Blue Tick badge! It is now visible on your profile.',
                            style: TextStyle(fontFamily: 'Inter', fontSize: 12,
                                color: Colors.white70, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepCard({
    required String title,
    required String subtitle,
    required bool isCompleted,
    required Widget statusWidget,
    required Widget? actionWidget,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCompleted ? Colors.green.withOpacity(0.4) : AppColors.grey200,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04),
              blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34, height: 34,
                decoration: BoxDecoration(
                  color: isCompleted ? Colors.green : AppColors.primary.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: isCompleted
                      ? const Icon(Icons.check, color: Colors.white, size: 18)
                      : const Icon(Icons.badge_outlined, color: AppColors.primary, size: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 14,
                            fontWeight: FontWeight.w700, color: AppColors.black)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 11,
                            color: AppColors.grey500)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          statusWidget,
          if (actionWidget != null) ...[
            const SizedBox(height: 14),
            actionWidget,
          ],
        ],
      ),
    );
  }
}