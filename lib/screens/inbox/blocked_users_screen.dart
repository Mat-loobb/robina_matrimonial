import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/chat_provider.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common_widgets.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  List<Map<String, dynamic>> _blockedUsers = [];
  bool _isLoading = true;
  final Set<String> _unblockingIds = {};

  @override
  void initState() {
    super.initState();
    _loadBlockedUsers();
  }

  Future<void> _loadBlockedUsers() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiClient.get('/chat/blocked-users');
      if (mounted) {
        setState(() {
          _blockedUsers = List<Map<String, dynamic>>.from(res.data ?? []);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _unblockUser(String userId, String name) async {
    final ok = await ConfirmDialog.show(context,
        title: 'Unblock User',
        message: 'Unblock $name?',
        confirmText: 'Unblock',
        isDanger: false);
    if (ok != true) return;

    setState(() => _unblockingIds.add(userId));
    try {
      await ApiClient.post('/chat/unblock?target_user_id=$userId');
      // ✅ ChatProvider se bhi remove karo
      if (mounted) {
        context.read<ChatProvider>().unblockUser(userId);
        setState(() {
          _blockedUsers.removeWhere(
                  (u) => (u['blocked_user_id'] ?? u['user_id']) == userId);
          _unblockingIds.remove(userId);
        });
        showAppSnackBar(context, '$name unblocked successfully');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _unblockingIds.remove(userId));
        showAppSnackBar(context, 'Failed to unblock', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Blocked Users',
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 18)),
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded,
                color: Colors.white, size: 22),
            onPressed: _loadBlockedUsers,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
          child: CircularProgressIndicator(color: AppColors.primary))
          : _blockedUsers.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80, height: 80,
              decoration: const BoxDecoration(
                  color: AppColors.primaryLight,
                  shape: BoxShape.circle),
              child: const Icon(Icons.block_rounded,
                  size: 40, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            const Text('No Blocked Users',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87)),
            const SizedBox(height: 6),
            Text('You have not blocked anyone',
                style: TextStyle(
                    fontSize: 13, color: Colors.grey[500])),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _blockedUsers.length,
        itemBuilder: (context, index) {
          final user = _blockedUsers[index];
          final userId =
              user['blocked_user_id'] ?? user['user_id'] ?? '';
          final name = user['name'] ?? user['full_name'] ?? 'User';
          final photo = user['photo'] ?? user['profile_photo'];
          final isUnblocking = _unblockingIds.contains(userId);

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 6),
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.primaryLight,
                  backgroundImage: (photo != null &&
                      photo.toString().isNotEmpty)
                      ? NetworkImage(photo.toString())
                      : null,
                  child: (photo == null ||
                      photo.toString().isEmpty)
                      ? Text(
                      name.isNotEmpty
                          ? name[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary))
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87)),
                      const SizedBox(height: 2),
                      Text('Blocked',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.red.shade400)),
                    ],
                  ),
                ),
                // ✅ Unblock button
                isUnblocking
                    ? const SizedBox(
                    width: 24, height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary))
                    : TextButton(
                  onPressed: () =>
                      _unblockUser(userId, name),
                  style: TextButton.styleFrom(
                    backgroundColor:
                    AppColors.primary.withValues(alpha: 0.08),
                    shape: RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 6),
                  ),
                  child: const Text('Unblock',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}