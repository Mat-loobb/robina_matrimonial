import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/storage_service.dart';
import 'post_model.dart';
import 'social_service.dart';
import 'social_provider.dart';
import 'post_fullscreen_screen.dart';
import 'comments_screen.dart';

class SocialProfileScreen extends StatefulWidget {
  final String userId;
  final bool isSelf;

  const SocialProfileScreen(
      {super.key, required this.userId, this.isSelf = false});

  @override
  State<SocialProfileScreen> createState() => _SocialProfileScreenState();
}

class _SocialProfileScreenState extends State<SocialProfileScreen> {
  SocialProfileModel? _profile;
  bool _isLoading = true;
  String _myUserId = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _myUserId = await StorageService.getUserId() ?? '';
    final userId =
    widget.userId == 'me' ? _myUserId : widget.userId;
    final profile = await SocialService.getSocialProfile(userId);
    if (mounted) {
      setState(() {
        _profile = profile;
        _isLoading = false;
      });
    }
  }

  Color get _avatarColor {
    if (_profile == null) return AppColors.primary;
    const colors = [
      Color(0xFF1B5E20), Color(0xFF2E7D32),
      Color(0xFF1565C0), Color(0xFF6A1B9A)
    ];
    return colors[_profile!.userName.length % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      body: _isLoading
          ? const Center(
          child: CircularProgressIndicator(color: AppColors.primary))
          : _profile == null
          ? const Center(child: Text('Profile not found'))
          : CustomScrollView(
        slivers: [
          // ── SliverAppBar ─────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 180,
            pinned: true,
            backgroundColor: AppColors.primary,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: AppColors.white),
              onPressed: () => Navigator.pop(context),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: AppColors.primaryDark),
                  
                  // Avatar Center
                  Positioned(
                    bottom: 15,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _avatarColor,
                          border: Border.all(
                              color: Colors.white, width: 3.5),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 10)
                          ]
                        ),
                        child: _profile!.photo != null &&
                            _profile!.photo!.isNotEmpty
                            ? ClipOval(
                            child: Image.network(
                                _profile!.photo!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    Center(
                                        child: Text(
                                            _profile!.initials,
                                            style: const TextStyle(
                                                fontSize: 28,
                                                fontWeight:
                                                FontWeight.w700,
                                                color: Colors
                                                    .white)))))
                            : Center(
                            child: Text(_profile!.initials,
                                style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white))),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Profile Info ──────────────────────────────────────────
          SliverToBoxAdapter(
            child: Container(
              color: AppColors.primaryDark,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(_profile!.userName,
                                    style: const TextStyle(fontFamily: 'Inter', fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.black)),
                              ),
                              if ((_profile!.verificationStatus ?? 'none').toLowerCase() == 'verified') ...[
                                const SizedBox(width: 6),
                                const BlueTick(size: 18),
                              ],
                            ],
                          ),
                          if (_profile!.city.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(children: [
                              const Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: AppColors.grey500),
                              const SizedBox(width: 4),
                              Text(_profile!.city,
                                  style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13,
                                      color: AppColors.grey600)),
                            ]),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── Stats ─────────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16),
                      child: Row(children: [
                        _StatBox(
                            label: 'Posts',
                            count: _profile!.postsCount),
                        const SizedBox(width: 10),
                        _StatBox(
                            label: 'Likes',
                            count: _profile!.totalLikes),
                        const SizedBox(width: 10),
                        _StatBox(
                            label: 'Comments',
                            count: _profile!.totalComments),
                      ]),
                    ),

                    const SizedBox(height: 20),

                    // ── Message button (other user only) ──────────
                    if (!widget.isSelf &&
                        widget.userId != 'me')
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16),
                        child: SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: OutlinedButton.icon(
                            icon: const Icon(
                                Icons
                                    .chat_bubble_outline_rounded,
                                size: 18),
                            label: const Text('Message',
                                style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 14,
                                    fontWeight:
                                    FontWeight.w600)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: const BorderSide(
                                  color: AppColors.primary,
                                  width: 1.5),
                              shape: RoundedRectangleBorder(
                                  borderRadius:
                                  BorderRadius.circular(10)),
                            ),
                            onPressed: () =>
                                Navigator.of(context).pushNamed(
                                  AppRoutes.chat,
                                  arguments: {
                                    'name': _profile!.userName,
                                    'userId': _profile!.userId,
                                    'photoUrl':
                                    _profile!.photo ?? '',
                                    'conversationId': '',
                                    'lastSeen': '',
                                    'userCode':
                                    _profile!.userCode,
                                  },
                                ),
                          ),
                        ),
                      ),

                    const SizedBox(height: 14),
                    const Divider(
                        height: 1, color: AppColors.grey200),
                  ],
                ),
              ),
            ),
          ),

          // ── Posts Header ──────────────────────────────────────────
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              padding:
              const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: const Row(children: [
                Icon(Icons.grid_on_rounded,
                    size: 16, color: AppColors.grey600),
                SizedBox(width: 6),
                Text('Posts',
                    style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black)),
              ]),
            ),
          ),

          // ── Posts ─────────────────────────────────────────────────
          _profile!.posts.isEmpty
              ? const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                  child: Text('No posts yet',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: AppColors.grey500))),
            ),
          )
              : SliverPadding(
            padding: const EdgeInsets.all(2),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                    (context, i) => _GridPostItem(
                  post: _profile!.posts[i],
                  isMine: widget.isSelf ||
                      widget.userId == 'me',
                  onDelete: () async {
                    final ok = await ConfirmDialog.show(
                        context,
                        title: 'Delete Post',
                        message:
                        'Delete this post permanently?',
                        confirmText: 'Delete',
                        isDanger: true);
                    if (ok == true && mounted) {
                      final success = await SocialService
                          .deletePost(
                          _profile!.posts[i].id);
                      if (success && mounted) {
                        setState(() {
                          _profile = SocialProfileModel(
                            userId: _profile!.userId,
                            userName: _profile!.userName,
                            userCode: _profile!.userCode,
                            city: _profile!.city,
                            photo: _profile!.photo,
                            postsCount:
                            _profile!.postsCount - 1,
                            totalLikes:
                            _profile!.totalLikes,
                            totalComments:
                            _profile!.totalComments,
                            posts: List.from(
                                _profile!.posts)
                              ..removeAt(i),
                          );
                        });
                        if (mounted) {
                          context
                              .read<SocialProvider>()
                              .deletePost(
                              _profile!.posts[i].id);
                        }
                      }
                    }
                  },
                ),
                childCount: _profile!.posts.length,
              ),
              gridDelegate:
              const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final int count;
  const _StatBox({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.primaryLight),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 4)
          ],
        ),
        child: Column(
          children: [
            Text('$count',
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.grey700)),
          ],
        ),
      ),
    );
  }
}

class _GridPostItem extends StatelessWidget {
  final PostModel post;
  final bool isMine;
  final VoidCallback onDelete;

  const _GridPostItem({
    required this.post,
    required this.isMine,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context, post.id);
      },
      onLongPress: isMine
          ? () => showModalBottomSheet(
        context: context,
        shape: const RoundedRectangleBorder(
            borderRadius:
            BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2))),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Colors.red),
                title: const Text('Delete Post',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  onDelete();
                },
              ),
            ],
          ),
        ),
      )
          : null,
      child: Container(
        color: AppColors.primaryLight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (post.mediaType == 'video' && post.mediaUrl != null)
              _VideoThumbnail(url: post.mediaUrl!)
            else if (post.mediaUrl != null && post.mediaUrl!.isNotEmpty)
              Image.network(post.mediaUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      _placeholder(post.mediaType))
            else if (post.mediaType == 'text')
              Container(
                color: AppColors.primaryLight,
                padding: const EdgeInsets.all(8),
                child: Center(
                  child: Text(
                    post.text ?? '',
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: AppColors.primaryDark),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              _placeholder(post.mediaType),

            if (post.mediaType == 'video')
              const Positioned(
                top: 6,
                right: 6,
                child: Icon(Icons.play_circle_outline_rounded,
                    color: Colors.white, size: 20),
              ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(String type) {
    return Container(
      color: AppColors.primaryLight,
      child: Center(
        child: Icon(
            type == 'video' ? Icons.videocam_rounded : Icons.image_rounded,
            color: AppColors.primary.withValues(alpha: 0.5),
            size: 26),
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
