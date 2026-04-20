import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../../theme/app_theme.dart';
import 'post_model.dart';

class PostFullscreenScreen extends StatefulWidget {
  final PostModel post;
  const PostFullscreenScreen({super.key, required this.post});

  @override
  State<PostFullscreenScreen> createState() => _PostFullscreenScreenState();
}

class _PostFullscreenScreenState extends State<PostFullscreenScreen> {
  VideoPlayerController? _videoCtrl;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (widget.post.mediaType == 'video' && widget.post.mediaUrl != null) {
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    _videoCtrl = VideoPlayerController.networkUrl(Uri.parse(widget.post.mediaUrl!));
    try {
      await _videoCtrl!.initialize();
      await _videoCtrl!.setLooping(true);
      await _videoCtrl!.play();
      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      debugPrint('Error loading video: $e');
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _videoCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // ── Centered Media content (Full Size) ────────────────────────
            Center(
              child: widget.post.mediaType == 'video'
                  ? (_isInitialized
                      ? SizedBox.expand(
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: SizedBox(
                              width: _videoCtrl!.value.size.width,
                              height: _videoCtrl!.value.size.height,
                              child: VideoPlayer(_videoCtrl!),
                            ),
                          ),
                        )
                      : const CircularProgressIndicator(color: Colors.white))
                  : widget.post.mediaType == 'text'
                      ? _TextPostThumbnail(text: widget.post.text ?? '')
                      : (widget.post.mediaUrl != null && widget.post.mediaUrl!.isNotEmpty)
                          ? Image.network(widget.post.mediaUrl!, fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => _placeholder)
                          : _placeholder,
            ),

            // Video play button overlay (only shows when paused)
            if (widget.post.mediaType == 'video' && _isInitialized)
              Center(
                child: AnimatedOpacity(
                  opacity: _videoCtrl!.value.isPlaying ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    width: 64, height: 64,
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget get _placeholder => Center(
    child: Image.asset(
      'assets/icons/app_icon.png',
      width: 120,
      height: 120,
      fit: BoxFit.contain,
    ),
  );
}

class _TextPostThumbnail extends StatelessWidget {
  final String text;
  const _TextPostThumbnail({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width * 0.9,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white12, width: 1),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 20,
          fontWeight: FontWeight.w500,
          color: Colors.white,
          height: 1.6,
        ),
      ),
    );
  }
}
