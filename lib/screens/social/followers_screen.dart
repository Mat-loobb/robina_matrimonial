import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common_widgets.dart';
import 'post_model.dart';
import 'social_service.dart';

class FollowersScreen extends StatefulWidget {
  final String userId;
  final String initialTab; // 'followers' | 'following'

  const FollowersScreen({super.key, required this.userId, this.initialTab = 'followers'});

  @override
  State<FollowersScreen> createState() => _FollowersScreenState();
}

class _FollowersScreenState extends State<FollowersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  late List<SocialUserModel> _followers;
  late List<SocialUserModel> _following;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab == 'following' ? 1 : 0,
    );
    _followers = SocialService.getDummyFollowers(widget.userId);
    _following = SocialService.getDummyFollowing(widget.userId);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<SocialUserModel> _filter(List<SocialUserModel> list) {
    if (_query.isEmpty) return list;
    return list.where((u) => u.name.toLowerCase().contains(_query.toLowerCase()) || u.city.toLowerCase().contains(_query.toLowerCase())).toList();
  }

  void _toggleFollow(String userId, bool currentlyFollowing, bool isInFollowersList) {
    setState(() {
      if (isInFollowersList) {
        final idx = _followers.indexWhere((u) => u.userId == userId);
        if (idx != -1) _followers[idx] = _followers[idx].copyWith(isFollowing: !currentlyFollowing);
      } else {
        final idx = _following.indexWhere((u) => u.userId == userId);
        if (idx != -1) _following[idx] = _following[idx].copyWith(isFollowing: !currentlyFollowing);
      }
    });
    showAppSnackBar(context, currentlyFollowing ? 'Unfollowed' : 'Now following!');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: const Text('Connections', style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.white),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.white,
          indicatorWeight: 3,
          tabs: [
            Tab(text: 'Followers (${_followers.length})'),
            Tab(text: 'Following (${_following.length})'),
          ],
          labelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600),
          unselectedLabelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13),
          labelColor: AppColors.white,
          unselectedLabelColor: Colors.white70,
        ),
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              height: 42,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
                decoration: InputDecoration(
                  hintText: 'Search by name or city...',
                  hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey400),
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.grey500, size: 18),
                  suffixIcon: _query.isNotEmpty
                      ? GestureDetector(onTap: () { _searchCtrl.clear(); setState(() => _query = ''); },
                          child: const Icon(Icons.close_rounded, color: AppColors.grey400, size: 16))
                      : null,
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.primaryMint, width: 1.5)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
                  filled: true, fillColor: AppColors.grey100,
                ),
              ),
            ),
          ),

          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _UserList(
                  users: _filter(_followers),
                  isFollowersList: true,
                  onToggleFollow: (userId, following) => _toggleFollow(userId, following, true),
                ),
                _UserList(
                  users: _filter(_following),
                  isFollowersList: false,
                  onToggleFollow: (userId, following) => _toggleFollow(userId, following, false),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserList extends StatelessWidget {
  final List<SocialUserModel> users;
  final bool isFollowersList;
  final Function(String userId, bool currentlyFollowing) onToggleFollow;

  const _UserList({required this.users, required this.isFollowersList, required this.onToggleFollow});

  @override
  Widget build(BuildContext context) {
    if (users.isEmpty) {
      return const Center(child: Text('No users found', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500)));
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: users.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 68, color: AppColors.grey200),
      itemBuilder: (context, i) => _UserTile(user: users[i], onToggleFollow: () => onToggleFollow(users[i].userId, users[i].isFollowing)),
    );
  }
}

class _UserTile extends StatelessWidget {
  final SocialUserModel user;
  final VoidCallback onToggleFollow;

  const _UserTile({required this.user, required this.onToggleFollow});

  Color get _avatarColor {
    const colors = [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF1565C0), Color(0xFF6A1B9A), Color(0xFF4527A0)];
    return colors[user.name.length % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 46, height: 46,
        decoration: BoxDecoration(shape: BoxShape.circle, color: _avatarColor),
        child: Center(child: Text(user.initials, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white))),
      ),
      title: Text(user.name, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.black)),
      subtitle: Row(
        children: [
          Text(user.city, style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey600)),
          if (user.matchScore > 0) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(6)),
              child: Text('${user.matchScore}% Match', style: const TextStyle(fontFamily: 'Inter', fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.primaryDark)),
            ),
          ],
        ],
      ),
      trailing: GestureDetector(
        onTap: onToggleFollow,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: user.isFollowing ? AppColors.primary : AppColors.white,
            border: Border.all(color: AppColors.primary, width: 1.5),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            user.isFollowing ? '✓ Following' : 'Follow',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: user.isFollowing ? AppColors.white : AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}