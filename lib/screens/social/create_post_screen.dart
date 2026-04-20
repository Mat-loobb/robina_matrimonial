import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common_widgets.dart';
import 'social_provider.dart';
import '../../services/api_client.dart';

class CreatePostScreen extends StatefulWidget {
  final String? initialType; // 'text' | 'image' | 'video'

  const CreatePostScreen({super.key, this.initialType});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final TextEditingController _textCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  File? _selectedFile;
  String _mediaType = 'text'; // text | image | video
  bool _isPosting = false;
  String _myName = '';
  String? _myPhoto;
  VideoPlayerController? _videoCtrl;

  @override
  void initState() {
    super.initState();
    _loadMyProfile();
    _textCtrl.addListener(() => setState(() {}));

    // Auto-open picker if initialType is image or video
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialType == 'image') {
        _pickImage();
      } else if (widget.initialType == 'video') {
        _pickVideo();
      }
    });
  }

  Future<void> _loadMyProfile() async {
    try {
      final r = await ApiClient.get('/profile/me');
      if (mounted) {
        setState(() {
          _myName = r.data['full_name'] ?? 'Me';
          _myPhoto = r.data['profile_photo'];
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _videoCtrl?.dispose();
    super.dispose();
  }

  bool get _canPost =>
      (_textCtrl.text.trim().isNotEmpty || _selectedFile != null) && !_isPosting;

  // ── Pick Image ───────────────────────────────────────────────────────────────
  Future<void> _pickImage({bool fromCamera = false}) async {
    try {
      final src = fromCamera ? ImageSource.camera : ImageSource.gallery;
      final f = await _picker.pickImage(source: src, imageQuality: 70);
      if (f == null) return;
      
      if (_videoCtrl != null) {
        await _videoCtrl?.dispose();
        _videoCtrl = null;
      }
      
      setState(() {
        _selectedFile = File(f.path);
        _mediaType = 'image';
      });
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Failed to pick image', isError: true);
    }
  }

  // ── Pick Video ───────────────────────────────────────────────────────────────
  Future<void> _pickVideo() async {
    try {
      final f = await _picker.pickVideo(source: ImageSource.gallery);
      if (f == null) return;
      
      if (_videoCtrl != null) {
        await _videoCtrl?.dispose();
      }
      
      final ctrl = VideoPlayerController.file(File(f.path));
      await ctrl.initialize();
      setState(() {
        _selectedFile = File(f.path);
        _mediaType = 'video';
        _videoCtrl = ctrl;
      });
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Failed to pick video', isError: true);
    }
  }

  void _removeMedia() {
    if (_videoCtrl != null) {
      _videoCtrl?.dispose();
      _videoCtrl = null;
    }
    setState(() {
      _selectedFile = null;
      _mediaType = 'text';
    });
  }

  // ── Submit ───────────────────────────────────────────────────────────────────
  Future<void> _submit() async {
    if (!_canPost) return;
    FocusScope.of(context).unfocus();
    setState(() => _isPosting = true);

    try {
      final success = await context.read<SocialProvider>().createPost(
        text: _textCtrl.text.trim().isEmpty ? null : _textCtrl.text.trim(),
        mediaType: _mediaType,
        file: _selectedFile,
      );

      if (!mounted) return;
      setState(() => _isPosting = false);

      if (success) {
        Navigator.pop(context, true);
      } else {
        showAppSnackBar(context, 'Failed to post. Please try again.', isError: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isPosting = false);
        showAppSnackBar(context, 'An error occurred while posting', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: AppColors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Create Post',
            style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.white)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: InkWell(
                onTap: _canPost ? _submit : null,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: _canPost ? AppColors.white : AppColors.white.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: _isPosting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              color: AppColors.primary, strokeWidth: 2))
                      : Text('Post',
                          style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _canPost ? AppColors.primary : AppColors.grey400)),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  _MyAvatar(name: _myName, photoUrl: _myPhoto),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_myName.isEmpty ? 'Me' : _myName,
                          style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black)),
                      const Text('Public post',
                          style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              color: AppColors.grey500)),
                    ],
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                controller: _textCtrl,
                maxLines: 6,
                minLines: 3,
                autofocus: widget.initialType == 'text' || widget.initialType == null,
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    color: AppColors.black,
                    height: 1.5),
                decoration: const InputDecoration(
                  hintText: "What's on your mind?",
                  hintStyle: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      color: AppColors.grey400),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),

            if (_selectedFile != null)
              Stack(
                children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: AppColors.primaryLight),
                    clipBehavior: Clip.antiAlias,
                    child: _mediaType == 'video' && _videoCtrl != null
                        ? AspectRatio(
                            aspectRatio: _videoCtrl!.value.isInitialized
                                ? _videoCtrl!.value.aspectRatio
                                : 16 / 9,
                            child: VideoPlayer(_videoCtrl!),
                          )
                        : Image.file(_selectedFile!,
                            fit: BoxFit.cover, width: double.infinity),
                  ),
                  Positioned(
                    top: 20,
                    right: 24,
                    child: GestureDetector(
                      onTap: _removeMedia,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                            color: Colors.black54, shape: BoxShape.circle),
                        child: const Icon(Icons.close_rounded,
                            color: Colors.white, size: 16),
                      ),
                    ),
                  ),
                  if (_mediaType == 'video')
                    Positioned.fill(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                              color: Colors.black38, shape: BoxShape.circle),
                          child: const Icon(Icons.play_arrow_rounded,
                              color: Colors.white, size: 32),
                        ),
                      ),
                    ),
                ],
              ),

            const SizedBox(height: 16),
            const Divider(color: AppColors.grey200, height: 1),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  _MediaBtn(
                    icon: Icons.photo_library_rounded,
                    label: 'Gallery',
                    color: const Color(0xFF43A047),
                    onTap: () => _pickImage(),
                  ),
                  _MediaBtn(
                    icon: Icons.camera_alt_rounded,
                    label: 'Camera',
                    color: AppColors.primary,
                    onTap: () => _pickImage(fromCamera: true),
                  ),
                  _MediaBtn(
                    icon: Icons.videocam_rounded,
                    label: 'Video',
                    color: const Color(0xFFE53935),
                    onTap: _pickVideo,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  const _MyAvatar({required this.name, this.photoUrl});

  String get _initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : 'M';
  }

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF1565C0),
      Color(0xFF6A1B9A), Color(0xFF4527A0),
    ];
    final color = colors[name.length % colors.length];
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      child: photoUrl != null && photoUrl!.isNotEmpty
          ? ClipOval(
              child: Image.network(photoUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Center(
                          child: Text(_initials,
                              style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)))))
          : Center(
              child: Text(_initials,
                  style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white))),
    );
  }
}

class _MediaBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _MediaBtn(
      {required this.icon,
      required this.label,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 6),
              Text(label,
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: color)),
            ],
          ),
        ),
      ),
    );
  }
}