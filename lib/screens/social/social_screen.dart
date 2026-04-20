import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common_widgets.dart';
import '../../services/storage_service.dart';
import 'social_provider.dart';
import 'post_model.dart';
import 'create_post_screen.dart';
import 'comments_screen.dart';
import 'post_fullscreen_screen.dart';
import 'social_profile_screen.dart';
import '../../services/api_client.dart';
import '../../providers/profile_provider.dart';

class SocialScreen extends StatefulWidget {
  const SocialScreen({super.key});

  @override
  State<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends State<SocialScreen> {
  final ScrollController _scrollCtrl = ScrollController();
  String _myUserId = '';
  String _myName = '';
  String? _myPhoto;

  @override
  void initState() {
    super.initState();
    _loadMyInfo();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SocialProvider>().loadFeed();
    });
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.position.pixels >=
          _scrollCtrl.position.maxScrollExtent - 300) {
        context.read<SocialProvider>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMyInfo() async {
    final id = await StorageService.getUserId() ?? '';
    setState(() => _myUserId = id);
    
    final prof = context.read<ProfileProvider>().myProfile;
    if (prof != null) {
      if (mounted) {
        setState(() {
          _myName = prof['full_name'] ?? 'Me';
          _myPhoto = prof['profile_photo'];
        });
      }
    }

    try {
      final r = await ApiClient.get('/profile/me');
      if (mounted && r.statusCode == 200) {
        setState(() {
          _myName = r.data['full_name'] ?? 'Me';
          _myPhoto = r.data['profile_photo'];
        });
      }
    } catch (_) {}
  }

  void _openProfile(String userId) async {
    final isSelf = userId == _myUserId;
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            SocialProfileScreen(userId: userId, isSelf: isSelf),
      ),
    );

    if (result is String && mounted) {
      _scrollToPost(result);
    }
  }

  void _scrollToPost(String postId) {
    final provider = context.read<SocialProvider>();
    final idx = provider.posts.indexWhere((p) => p.id == postId);
    if (idx != -1) {
      final targetOffset = (idx + 1) * 450.0; 
      _scrollCtrl.animateTo(
        targetOffset.clamp(0, _scrollCtrl.position.maxScrollExtent),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  void _handleShare(PostModel post) {
    final String shareText = post.text ?? "Check out this post on Robina Social!";
    Share.share("$shareText\n\nShared via Robina Matrimonial App");
  }

  void _navigateToCreatePost(String? initialType) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreatePostScreen(initialType: initialType),
      ),
    );
  }

  void _showPostOptions(BuildContext context, PostModel post, SocialProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        elevation: 10,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60, height: 60,
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 32),
              ),
              const SizedBox(height: 20),
              const Text('Delete Post?', 
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Inter', fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.black)
              ),
              const SizedBox(height: 10),
              const Text('This action cannot be undone. Are you sure you want to remove this post?', 
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey600, height: 1.5)
              ),
              const SizedBox(height: 28),
              
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final success = await provider.deletePost(post.id);
                    if (mounted) {
                      if (success) {
                        showAppSnackBar(context, 'Post deleted successfully');
                      } else {
                        showAppSnackBar(context, 'Failed to delete post', isError: true);
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.red,
                    elevation: 2,
                    shadowColor: Colors.black26,
                    side: const BorderSide(color: Colors.red, width: 1.2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Delete Post', 
                    style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700)
                  ),
                ),
              ),
              const SizedBox(height: 14),
              
              GestureDetector(
                onTap: () => Navigator.pop(ctx),
                child: const Text('Cancel', 
                  style: TextStyle(fontFamily: 'Inter', color: AppColors.grey500, fontSize: 14, fontWeight: FontWeight.w600)
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      body: Column(
        children: [
          const _SocialAppBar(),
          Expanded(
            child: Consumer<SocialProvider>(
              builder: (context, provider, _) {
                if (provider.isLoading) {
                  return const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primary));
                }
                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => provider.loadFeed(),
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    padding: EdgeInsets.zero,
                    itemCount: provider.posts.length + 2,
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return _CreateBox(
                          key: ValueKey(_myPhoto ?? 'empty_photo'),
                          myName: _myName,
                          myPhoto: _myPhoto,
                          myUserId: _myUserId,
                          onTap: (type) => _navigateToCreatePost(type),
                          onProfileTap: () => _openProfile(_myUserId),
                        );
                      }

                      if (provider.posts.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.only(top: 40),
                          child: EmptyState(
                            icon: Icons.dynamic_feed_outlined,
                            title: 'No posts yet',
                            subtitle:
                            'Be the first to share something!',
                          ),
                        );
                      }

                      final idx = i - 1;
                      if (idx >= provider.posts.length) {
                        return provider.isLoadingMore
                            ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(
                                child: CircularProgressIndicator(
                                    color: AppColors.primary,
                                    strokeWidth: 2)))
                            : const SizedBox.shrink();
                      }

                      final post = provider.posts[idx];
                      return _PostCard(
                        post: post,
                        myUserId: _myUserId,
                        onLike: () => provider.toggleLike(post.id),
                        onComment: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => CommentsSheet(
                              post: post,
                              onCommentAdded: (comment) =>
                                  provider.addComment(post.id, comment.text),
                            ),
                          );
                        },
                        onShare: () => _handleShare(post),
                        onOpenMedia: () {
                          if (post.mediaType != 'text') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      PostFullscreenScreen(post: post)),
                            );
                          }
                        },
                        onProfile: () => _openProfile(post.userId),
                        onDelete: post.isMine
                            ? () => _showPostOptions(context, post, provider)
                            : null,
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SocialAppBar extends StatelessWidget {
  const _SocialAppBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.primary,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 56,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: const Center(
            child: Text('Robina Social',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.white)),
          ),
        ),
      ),
    );
  }
}

class _CreateBox extends StatelessWidget {
  final String myName;
  final String? myPhoto;
  final String myUserId;
  final Function(String?) onTap;
  final VoidCallback onProfileTap;

  const _CreateBox({
    super.key,
    required this.myName,
    required this.myPhoto,
    required this.myUserId,
    required this.onTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: onProfileTap,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.white, width: 2),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8)
                ],
              ),
              child: ClipOval(
                child: (myPhoto != null && myPhoto!.isNotEmpty) 
                  ? Image.network(
                      myPhoto!,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _InitialPlaceholder(name: myName, size: 48),
                    )
                  : _InitialPlaceholder(name: myName, size: 48),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: () => onTap('text'),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.primary.withOpacity(0.5), width: 1.5),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 2))
                  ],
                ),
                child: const Text("What's on your mind?",
                    style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.grey600)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InitialPlaceholder extends StatelessWidget {
  final String name;
  final double size;
  const _InitialPlaceholder({required this.name, required this.size});

  @override
  Widget build(BuildContext context) {
    final initials = name.isNotEmpty 
        ? name.trim().split(' ').where((e) => e.isNotEmpty).map((e) => e[0]).take(2).join().toUpperCase() 
        : 'M';
    const colors = [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF1565C0), Color(0xFF6A1B9A)];
    final color = colors[name.length % colors.length];
    
    return Container(
      width: size,
      height: size,
      color: color,
      child: Center(
        child: Text(initials,
          style: TextStyle(color: Colors.white, fontSize: size * 0.4, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final PostModel post;
  final String myUserId;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onShare;
  final VoidCallback onOpenMedia;
  final VoidCallback onProfile;
  final VoidCallback? onDelete;

  const _PostCard({
    required this.post,
    required this.myUserId,
    required this.onLike,
    required this.onComment,
    required this.onShare,
    required this.onOpenMedia,
    required this.onProfile,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 6),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onProfile,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(shape: BoxShape.circle),
                    child: ClipOval(
                      child: (post.userPhotoUrl != null && post.userPhotoUrl!.isNotEmpty)
                        ? Image.network(
                            post.userPhotoUrl!,
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => _InitialPlaceholder(name: post.userName, size: 40),
                          )
                        : _InitialPlaceholder(name: post.userName, size: 40),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: onProfile,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(post.userName,
                                  style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.black),
                                  overflow: TextOverflow.ellipsis),
                            ),
                            if ((post.verificationStatus ?? 'none').toLowerCase() == 'verified') ...[
                              const SizedBox(width: 4),
                              const BlueTick(size: 13),
                            ],
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${post.userCity.isNotEmpty ? post.userCity : ''}${post.userCity.isNotEmpty ? ' • ' : ''}${post.timeAgo}',
                          style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              color: AppColors.grey500),
                        ),
                      ],
                    ),
                  ),
                ),
                if (post.isMine && onDelete != null)
                  IconButton(
                    icon: const Icon(Icons.more_vert_rounded, color: AppColors.grey500, size: 20),
                    onPressed: onDelete,
                  ),
              ],
            ),
          ),

          if (post.text != null && post.text!.isNotEmpty)
            post.mediaType == 'text'
                ? Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(post.text!,
                  style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      color: AppColors.primaryDark,
                      height: 1.5)),
            )
                : Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(post.text!,
                  style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: AppColors.black,
                      height: 1.5)),
            ),

          if (post.mediaType != 'text' &&
              post.mediaUrl != null &&
              post.mediaUrl!.isNotEmpty)
            GestureDetector(
              onTap: onOpenMedia,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (post.mediaType == 'video')
                      _VideoThumbnail(url: post.mediaUrl!)
                    else
                      Image.network(
                        post.mediaUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => _MediaPlaceholder(type: post.mediaType),
                      ),
                    if (post.mediaType == 'video')
                      const Center(child: _PlayButton()),
                  ],
                ),
              ),
            ),

          if (post.likeCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Text(
                '❤️  ${post.likeCount} ${post.likeCount == 1 ? "like" : "likes"}',
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppColors.grey600),
              ),
            ),

          if (post.previewComments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: GestureDetector(
                onTap: onComment,
                child: RichText(
                  text: TextSpan(children: [
                    TextSpan(
                      text: '${post.previewComments.first.userName}: ',
                      style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black),
                    ),
                    TextSpan(
                      text: post.previewComments.first.text,
                      style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: AppColors.grey700),
                    ),
                    if (post.commentCount > 1)
                      TextSpan(
                        text: '  +${post.commentCount - 1} more',
                        style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            color: AppColors.grey500),
                      ),
                  ]),
                ),
              ),
            ),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Divider(height: 14, color: AppColors.grey200),
          ),
          Row(
            children: [
              _ActionBtn(
                icon: post.isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                label: post.likeCount > 0 ? '${post.likeCount}' : 'Like',
                color: post.isLiked
                    ? const Color(0xFFE53935)
                    : AppColors.grey600,
                onTap: onLike,
              ),
              _ActionBtn(
                icon: Icons.chat_bubble_outline_rounded,
                label: post.commentCount > 0
                    ? '${post.commentCount}'
                    : 'Comment',
                color: AppColors.grey600,
                onTap: onComment,
              ),
              _ActionBtn(
                icon: Icons.reply_rounded,
                label: 'Share',
                color: AppColors.grey600,
                onTap: onShare,
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _VideoThumbnail extends StatefulWidget {
  final String url;
  const _VideoThumbnail({required this.url});

  @override
  State<_VideoThumbnail> createState() => _VideoThumbnailState();
}

class _VideoThumbnailState extends State<_VideoThumbnail> {
  late VideoPlayerController _ctrl;
  bool _isInit = false;

  @override
  void initState() {
    super.initState();
    _ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (mounted) setState(() => _isInit = true);
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInit) return Container(color: AppColors.grey200);
    return VideoPlayer(_ctrl);
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ActionBtn(
      {required this.icon,
        required this.label,
        required this.color,
        required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: color,
                      fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MediaPlaceholder extends StatelessWidget {
  final String type;
  const _MediaPlaceholder({required this.type});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.primaryLight,
      child: Center(
        child: Icon(
            type == 'video' ? Icons.videocam_rounded : Icons.image_rounded,
            size: 40,
            color: AppColors.primary.withOpacity(0.5)),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.85),
          shape: BoxShape.circle),
      child:
      const Icon(Icons.play_arrow_rounded, color: AppColors.white, size: 30),
    );
  }
}

class _SocialAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double size;
  const _SocialAvatar(
      {required this.name, this.photoUrl, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(shape: BoxShape.circle),
      child: ClipOval(
        child: (photoUrl != null && photoUrl!.isNotEmpty)
          ? Image.network(
              photoUrl!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => _InitialPlaceholder(name: name, size: size),
            )
          : _InitialPlaceholder(name: name, size: size),
      ),
    );
  }
}
