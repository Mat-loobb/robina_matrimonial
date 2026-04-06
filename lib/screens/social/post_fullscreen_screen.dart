import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';
import 'post_model.dart';

class PostFullscreenScreen extends StatefulWidget {
  final PostModel post;
  const PostFullscreenScreen({super.key, required this.post});

  @override
  State<PostFullscreenScreen> createState() => _PostFullscreenScreenState();
}

class _PostFullscreenScreenState extends State<PostFullscreenScreen> {
  bool _isPlaying = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => setState(() => _showControls = !_showControls),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Media content
            Center(
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: widget.post.mediaUrl != null && widget.post.mediaUrl!.isNotEmpty
                    ? Image.network(widget.post.mediaUrl!, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => _placeholder)
                    : _placeholder,
              ),
            ),

            // Video play button
            if (widget.post.mediaType == 'video')
              Center(
                child: GestureDetector(
                  onTap: () => setState(() => _isPlaying = !_isPlaying),
                  child: AnimatedOpacity(
                    opacity: !_isPlaying || _showControls ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      width: 64, height: 64,
                      decoration: BoxDecoration(
                        color: Colors.black45,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Icon(
                        _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: Colors.white, size: 36,
                      ),
                    ),
                  ),
                ),
              ),

            // Top controls
            AnimatedOpacity(
              opacity: _showControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(widget.post.userName, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white)),
                            Text(widget.post.timeAgo, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: Colors.white70)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom caption
            if (widget.post.text != null && widget.post.text!.isNotEmpty)
              Positioned(
                bottom: 0, left: 0, right: 0,
                child: AnimatedOpacity(
                  opacity: _showControls ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Colors.black87, Colors.transparent],
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                    child: Text(
                      widget.post.text!,
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: Colors.white, height: 1.5),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget get _placeholder => Container(
    color: AppColors.primaryMint,
    child: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            widget.post.mediaType == 'video' ? Icons.videocam_rounded : Icons.image_rounded,
            size: 60, color: AppColors.primary.withOpacity(0.5),
          ),
          const SizedBox(height: 10),
          const Text('Media not available', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500)),
        ],
      ),
    ),
  );
}