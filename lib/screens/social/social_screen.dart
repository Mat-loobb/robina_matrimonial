import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common_widgets.dart';
import 'social_provider.dart';
import 'post_model.dart';
import 'create_post_screen.dart';
import 'comments_screen.dart';
import 'post_fullscreen_screen.dart';
import 'social_profile_screen.dart';

class SocialScreen extends StatefulWidget {
  const SocialScreen({super.key});

  @override
  State<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends State<SocialScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SocialProvider>().loadFeed();
    });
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
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }
                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () async {
                    provider.loadFeed();
                    await Future.delayed(const Duration(milliseconds: 700));
                  },
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: provider.posts.isEmpty ? 2 : provider.posts.length + 1,
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return _CreateBox(
                          onTap: () async {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const CreatePostScreen()),
                            );
                            if (result != null && result is PostModel) {
                              if (!context.mounted) return;
                              context.read<SocialProvider>().addPost(result);
                            }
                          },
                        );
                      }
                      if (provider.posts.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.only(top: 40),
                          child: EmptyState(
                            icon: Icons.dynamic_feed_outlined,
                            title: 'No posts yet',
                            subtitle: 'Be the first to share something with the community!',
                          ),
                        );
                      }
                      final index = i - 1;
                      return _PostCard(
                        post: provider.posts[index],
                        onLike: () => provider.toggleLike(provider.posts[index].id),
                        onFollow: () => provider.toggleFollow(provider.posts[index].id),
                        onComment: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => CommentsSheet(
                              post: provider.posts[index],
                              onCommentAdded: (comment) {
                                provider.addComment(provider.posts[index].id, comment);
                              },
                            ),
                          );
                        },
                        onShare: () => _showShareSheet(context),
                        onOpenMedia: () {
                          if (provider.posts[index].mediaType != 'text') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PostFullscreenScreen(
                                  post: provider.posts[index],
                                ),
                              ),
                            );
                          }
                        },
                        onProfile: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SocialProfileScreen(
                                userId: provider.posts[index].userId,
                              ),
                            ),
                          );
                        },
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

  void _showShareSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ShareSheet(),
    );
  }
}

// ── AppBar ───────────────────────────────────────────────────────────────────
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
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: const Row(
            children: [
              Text(
                'Robina Social',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Create Box (Facebook Style) ──────────────────────────────────────────────
class _CreateBox extends StatelessWidget {
  final VoidCallback onTap;
  const _CreateBox({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SocialProfileScreen(userId: 'me', isSelf: true))),
                child: const SocialUserAvatar(name: 'Me', photoUrl: null, size: 38),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.grey300),
                    ),
                    child: const Text(
                      'What\'s on your mind?',
                      style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey600),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.grey200),
          const SizedBox(height: 12),
          Row(
            children: [
              _MediaBtn(icon: Icons.edit_note_rounded, label: 'Text', onTap: onTap),
              _MediaBtn(icon: Icons.photo_library_rounded, label: 'Image', onTap: onTap),
              _MediaBtn(icon: Icons.videocam_rounded, label: 'Video', onTap: onTap),
            ],
          ),
        ],
      ),
    );
  }
}

class _MediaBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _MediaBtn({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: AppColors.primaryLight.withOpacity(0.5),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.primary.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: AppColors.primaryDark),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.primaryDark, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Post Card ────────────────────────────────────────────────────────────────
class _PostCard extends StatelessWidget {
  final PostModel post;
  final VoidCallback onLike;
  final VoidCallback onFollow;
  final VoidCallback onComment;
  final VoidCallback onShare;
  final VoidCallback onOpenMedia;
  final VoidCallback onProfile;

  const _PostCard({
    required this.post,
    required this.onLike,
    required this.onFollow,
    required this.onComment,
    required this.onShare,
    required this.onOpenMedia,
    required this.onProfile,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onProfile,
                  child: _UserAvatar(name: post.userName, photoUrl: post.userPhotoUrl, size: 40),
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
                              child: Text(
                                post.userName,
                                style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.black),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(8)),
                              child: Text('${post.matchScore}% Match', style: const TextStyle(fontFamily: 'Inter', fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.primaryDark)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${post.userCity} • ${post.timeAgo}',
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Follow button
                GestureDetector(
                  onTap: onFollow,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: post.isFollowing ? AppColors.primary : AppColors.white,
                      border: Border.all(color: AppColors.primary, width: 1.5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      post.isFollowing ? '✓ Following' : 'Follow',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: post.isFollowing ? AppColors.white : AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Text
          if (post.text != null && post.text!.isNotEmpty)
            post.mediaType == 'text' && (post.mediaUrl == null || post.mediaUrl!.isEmpty)
                ? Container(
                    margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(post.text!, style: const TextStyle(fontFamily: 'Inter', fontSize: 15, color: AppColors.primaryDark, height: 1.5)),
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Text(post.text!, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, color: AppColors.black, height: 1.5)),
                  ),

          // Media (image or video) 16:9
          if (post.mediaType != 'text')
            GestureDetector(
              onTap: onOpenMedia,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  color: AppColors.primaryMint,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      post.mediaUrl != null && post.mediaUrl!.isNotEmpty
                          ? Image.network(post.mediaUrl!, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _MediaPlaceholder(type: post.mediaType))
                          : _MediaPlaceholder(type: post.mediaType),
                      if (post.mediaType == 'video')
                        const Center(
                          child: _PlayButton(),
                        ),
                      Positioned(
                        bottom: 8, right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
                          child: Text(
                            post.mediaType == 'video' ? '▶ Video' : '🔍 Tap to expand',
                            style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Like count
          if (post.likeCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Text(
                '❤️  ${post.likeCount} ${post.likeCount == 1 ? "person" : "people"} liked this',
                style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey600),
              ),
            ),

          // Comment preview
          if (post.previewComments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _UserAvatar(name: post.previewComments.first.userName, photoUrl: null, size: 22),
                  const SizedBox(width: 6),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: '${post.previewComments.first.userName}: ',
                            style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.black),
                          ),
                          TextSpan(
                            text: post.previewComments.first.text,
                            style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey700),
                          ),
                          if (post.commentCount > 1)
                            TextSpan(
                              text: '  +${post.commentCount - 1} more',
                              style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Action buttons
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Divider(height: 14, color: AppColors.grey200),
          ),
          Row(
            children: [
              _ActionBtn(
                icon: post.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                label: 'Like',
                color: post.isLiked ? const Color(0xFFE53935) : AppColors.grey600,
                onTap: onLike,
              ),
              _ActionBtn(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'Comment',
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

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ActionBtn({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 5),
              Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: color, fontWeight: FontWeight.w500)),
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
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(type == 'video' ? Icons.videocam_rounded : Icons.image_rounded, size: 40, color: AppColors.primary.withOpacity(0.5)),
          const SizedBox(height: 6),
          Text(type == 'video' ? 'Video' : 'Image', style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey500)),
        ],
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52, height: 52,
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.85),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.play_arrow_rounded, color: AppColors.white, size: 30),
    );
  }
}

// ── Share Sheet ──────────────────────────────────────────────────────────────
class _ShareSheet extends StatelessWidget {
  const _ShareSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          const Text('Share via', style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.black)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _ShareItem(icon: Icons.chat_bubble_rounded, label: 'WhatsApp', color: const Color(0xFF25D366), onTap: () { Navigator.pop(context); showAppSnackBar(context, 'Shared on WhatsApp!'); }),
              _ShareItem(icon: Icons.link_rounded, label: 'Copy Link', color: AppColors.primary, onTap: () { Navigator.pop(context); showAppSnackBar(context, 'Link copied!'); }),
              _ShareItem(icon: Icons.download_rounded, label: 'Save', color: const Color(0xFF1565C0), onTap: () { Navigator.pop(context); showAppSnackBar(context, 'Saved to gallery!'); }),
              _ShareItem(icon: Icons.flag_outlined, label: 'Report', color: AppColors.error, onTap: () { Navigator.pop(context); showAppSnackBar(context, 'Post reported.'); }),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShareItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ShareItem({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 5),
          Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey700)),
        ],
      ),
    );
  }
}

// ── Reusable UserAvatar ──────────────────────────────────────────────────────
class _UserAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double size;

  const _UserAvatar({required this.name, required this.photoUrl, required this.size});

  String get _initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  Color get _color {
    const colors = [
      Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF1565C0),
      Color(0xFF6A1B9A), Color(0xFF4527A0), Color(0xFFAD1457),
    ];
    return colors[name.length % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: _color),
      child: photoUrl != null && photoUrl!.isNotEmpty
          ? ClipOval(child: Image.network(photoUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _initText))
          : _initText,
    );
  }

  Widget get _initText => Center(
    child: Text(_initials, style: TextStyle(fontFamily: 'Inter', fontSize: size * 0.32, fontWeight: FontWeight.w700, color: Colors.white)),
  );
}

// Export this widget so other files can use it
class SocialUserAvatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double size;

  const SocialUserAvatar({super.key, required this.name, required this.photoUrl, required this.size});

  String get _initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  Color get _color {
    const colors = [
      Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF1565C0),
      Color(0xFF6A1B9A), Color(0xFF4527A0), Color(0xFFAD1457),
    ];
    return colors[name.length % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: _color),
      child: photoUrl != null && photoUrl!.isNotEmpty
          ? ClipOval(child: Image.network(photoUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _initText))
          : _initText,
    );
  }

  Widget get _initText => Center(
    child: Text(_initials, style: TextStyle(fontFamily: 'Inter', fontSize: size * 0.32, fontWeight: FontWeight.w700, color: Colors.white)),
  );
}