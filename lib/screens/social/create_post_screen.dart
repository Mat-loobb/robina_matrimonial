import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common_widgets.dart';
import 'post_model.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final TextEditingController _textCtrl = TextEditingController();
  String _selectedMediaType = 'none'; // none | image | video
  bool _isPosting = false;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  bool get _canPost => _textCtrl.text.trim().isNotEmpty || _selectedMediaType != 'none';

  void _selectMedia(String type) {
    setState(() => _selectedMediaType = type);
    showAppSnackBar(context, type == 'image' ? 'Image selected (dummy)' : type == 'camera' ? 'Camera opened (dummy)' : 'Video selected (dummy)');
    if (type != 'none') setState(() => _selectedMediaType = type == 'camera' ? 'image' : type);
  }

  void _removeMedia() => setState(() => _selectedMediaType = 'none');

  void _submitPost() async {
    final text = _textCtrl.text.trim();
    if (!_canPost) {
      showAppSnackBar(context, 'Please write something or add media first.', isError: true);
      return;
    }
    setState(() => _isPosting = true);
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    final newPost = PostModel(
      id: 'new_${DateTime.now().millisecondsSinceEpoch}',
      userId: 'me',
      userName: 'Me',
      userCity: 'Multan',
      text: text.isEmpty ? null : text,
      mediaType: _selectedMediaType == 'none' ? 'text' : _selectedMediaType,
      mediaUrl: '',
      likeCount: 0,
      commentCount: 0,
      isLiked: false,
      isFollowing: false,
      matchScore: 0,
      createdAt: DateTime.now(),
    );

    setState(() => _isPosting = false);
    Navigator.pop(context, newPost);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: const Text('Create Post', style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.white)),
        leading: IconButton(icon: const Icon(Icons.close_rounded, color: AppColors.white), onPressed: () => Navigator.pop(context)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: _canPost && !_isPosting ? _submitPost : null,
              style: TextButton.styleFrom(
                backgroundColor: _canPost ? AppColors.white : AppColors.white.withOpacity(0.4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              ),
              child: _isPosting
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2))
                  : Text('Post', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: _canPost ? AppColors.primary : AppColors.grey400)),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  Container(
                    width: 44, height: 44,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primaryMint),
                    child: const Center(child: Text('Me', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primary))),
                  ),
                  const SizedBox(width: 10),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your Name', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.black)),
                      Text('Public post', style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500)),
                    ],
                  ),
                ],
              ),
            ),

            // Text input
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                controller: _textCtrl,
                onChanged: (_) => setState(() {}),
                maxLines: 6,
                minLines: 3,
                autofocus: true,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 16, color: AppColors.black, height: 1.5),
                decoration: const InputDecoration(
                  hintText: 'What\'s on your mind?',
                  hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 16, color: AppColors.grey400),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  filled: false,
                ),
              ),
            ),

            // Media preview
            if (_selectedMediaType != 'none')
              Stack(
                children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.primaryMint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _selectedMediaType == 'video' ? Icons.videocam_rounded : Icons.image_rounded,
                                size: 48, color: AppColors.primary.withOpacity(0.6),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _selectedMediaType == 'video' ? 'Video selected' : 'Image selected',
                                style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.primary),
                              ),
                              const Text('(dummy preview)', style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 20, right: 24,
                    child: GestureDetector(
                      onTap: _removeMedia,
                      child: Container(
                        width: 28, height: 28,
                        decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                        child: const Icon(Icons.close_rounded, color: Colors.white, size: 16),
                      ),
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 16),
            const Divider(color: AppColors.grey200, height: 1),

            // Media buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  _PostMediaBtn(icon: Icons.photo_library_rounded, label: 'Gallery', color: const Color(0xFF43A047), onTap: () => _selectMedia('image')),
                  _PostMediaBtn(icon: Icons.camera_alt_rounded, label: 'Camera', color: AppColors.primary, onTap: () => _selectMedia('camera')),
                  _PostMediaBtn(icon: Icons.videocam_rounded, label: 'Video', color: const Color(0xFFE53935), onTap: () => _selectMedia('video')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostMediaBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _PostMediaBtn({required this.icon, required this.label, required this.color, required this.onTap});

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
              Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}