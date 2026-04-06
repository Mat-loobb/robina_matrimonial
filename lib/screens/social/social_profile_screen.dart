import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import 'post_model.dart';
import 'social_service.dart';
import 'followers_screen.dart';
import 'post_fullscreen_screen.dart';

class SocialProfileScreen extends StatefulWidget {
  final String userId;
  final bool isSelf;

  const SocialProfileScreen({super.key, required this.userId, this.isSelf = false});

  @override
  State<SocialProfileScreen> createState() => _SocialProfileScreenState();
}

class _SocialProfileScreenState extends State<SocialProfileScreen> {
  late SocialUserModel _user;
  late List<PostModel> _posts;

  @override
  void initState() {
    super.initState();
    _user = SocialService.getDummyUser(widget.userId);
    _posts = SocialService.getDummyUserPosts(widget.userId);
  }

  void _toggleFollow() {
    setState(() {
      _user = _user.copyWith(
        isFollowing: !_user.isFollowing,
        followersCount: _user.isFollowing ? _user.followersCount - 1 : _user.followersCount + 1,
      );
    });
    showAppSnackBar(context, _user.isFollowing ? 'Now following ${_user.name}' : 'Unfollowed ${_user.name}');
  }

  Color get _avatarColor {
    const colors = [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF1565C0), Color(0xFF6A1B9A)];
    return colors[_user.name.length % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      body: CustomScrollView(
        slivers: [
          // Cover + Avatar SliverAppBar
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            backgroundColor: AppColors.primary,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.white),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              if (!widget.isSelf)
                IconButton(
                  icon: const Icon(Icons.more_vert_rounded, color: AppColors.white),
                  onPressed: () => _showOptionsSheet(context),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: AppColors.primaryDark),
                  Positioned(
                    bottom: -12, left: 16,
                    child: Container(
                      width: 72, height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _avatarColor,
                        border: Border.all(color: AppColors.primaryMint, width: 3),
                      ),
                      child: Center(child: Text(_user.initials, style: const TextStyle(fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white))),
                    ),
                  ),
                ],
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Container(
              color: AppColors.primaryDark, // Bridges seamlessly with FlexibleSpaceBar
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.primaryMint, // Green shade requested
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Space for avatar overflow
                    const SizedBox(height: 16),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_user.name, style: const TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.black)),
                                const SizedBox(height: 2),
                                Text(
                                  '${_user.city} • ${_user.age} yrs • ${_user.profession}',
                                  style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey600),
                                ),
                                if (_user.matchScore > 0) ...[
                                  const SizedBox(height: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(8)),
                                    child: Text('${_user.matchScore}% Match', style: const TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryDark)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_user.bio != null && _user.bio!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Text(_user.bio!, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey700, height: 1.5)),
                      ),

                    const SizedBox(height: 10),

                    // Stats row
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _StatBox(label: 'Posts', count: _user.postsCount, onTap: null),
                        const SizedBox(width: 10),
                        _StatBox(
                          label: 'Followers',
                          count: _user.followersCount,
                          onTap: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => FollowersScreen(userId: widget.userId, initialTab: 'followers'),
                          )),
                        ),
                        const SizedBox(width: 10),
                        _StatBox(
                          label: 'Following',
                          count: _user.followingCount,
                          onTap: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => FollowersScreen(userId: widget.userId, initialTab: 'following'),
                          )),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Action buttons
                  if (!widget.isSelf)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 40,
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                                label: const Text('Message', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  side: const BorderSide(color: AppColors.primary, width: 1.5),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: () => Navigator.of(context).pushNamed(AppRoutes.chat, arguments: {'name': _user.name, 'userId': _user.userId}),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 40,
                              child: ElevatedButton.icon(
                                icon: Icon(_user.isFollowing ? Icons.person_remove_outlined : Icons.person_add_outlined, size: 16),
                                label: Text(_user.isFollowing ? 'Following' : 'Follow', style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _user.isFollowing ? AppColors.grey200 : AppColors.primary,
                                  foregroundColor: _user.isFollowing ? AppColors.grey700 : AppColors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: _toggleFollow,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity, height: 40,
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit Profile', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary, width: 1.5),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () => Navigator.of(context).pushNamed(AppRoutes.editProfile),
                        ),
                      ),
                    ),

                  const SizedBox(height: 14),
                  const Divider(height: 1, color: AppColors.grey300),
                ],
              ),
            ),
          ),
        ),

          // Posts header
          SliverToBoxAdapter(
            child: Container(
              color: AppColors.white,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: const Row(
                children: [
                  Icon(Icons.grid_on_rounded, size: 16, color: AppColors.grey600),
                  SizedBox(width: 6),
                  Text('Posts', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.black)),
                ],
              ),
            ),
          ),

          // Posts grid
          _posts.isEmpty
              ? const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: Text('No posts yet', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500))),
                  ),
                )
              : SliverPadding(
                  padding: const EdgeInsets.all(2),
                  sliver: SliverGrid(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _GridPostItem(post: _posts[i]),
                      childCount: _posts.length,
                    ),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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

  void _showOptionsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            ListTile(
              leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppColors.error.withOpacity(0.1), shape: BoxShape.circle), child: const Icon(Icons.flag_rounded, color: AppColors.error, size: 20)),
              title: const Text('Report User', style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.error)),
              onTap: () { Navigator.pop(context); showAppSnackBar(context, 'Report submitted.'); }
            ),
            ListTile(
              leading: Container(padding: const EdgeInsets.all(8), decoration: const BoxDecoration(color: AppColors.grey200, shape: BoxShape.circle), child: const Icon(Icons.block_rounded, color: AppColors.black, size: 20)),
              title: const Text('Block User', style: TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.black)),
              onTap: () { Navigator.pop(context); showAppSnackBar(context, 'User blocked.'); }
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final int count;
  final VoidCallback? onTap;
  const _StatBox({required this.label, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.primaryLight),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 2, offset: const Offset(0, 1))],
          ),
          child: Column(
            children: [
              Text('$count', style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.grey700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _GridPostItem extends StatelessWidget {
  final PostModel post;
  const _GridPostItem({required this.post});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (post.mediaType != 'text') {
          Navigator.push(context, MaterialPageRoute(builder: (_) => PostFullscreenScreen(post: post)));
        }
      },
      child: Container(
        color: AppColors.primaryMint,
        child: Stack(
          fit: StackFit.expand,
          children: [
            post.mediaUrl != null && post.mediaUrl!.isNotEmpty
                ? Image.network(post.mediaUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _placeholder(post.mediaType))
                : _placeholder(post.mediaType),
            if (post.mediaType == 'video')
              const Center(child: Icon(Icons.play_circle_outline_rounded, color: Colors.white, size: 28)),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(String type) {
    return Container(
      color: AppColors.primaryLight,
      child: Center(child: Icon(type == 'video' ? Icons.videocam_rounded : Icons.image_rounded, color: AppColors.primary.withOpacity(0.5), size: 26)),
    );
  }
}