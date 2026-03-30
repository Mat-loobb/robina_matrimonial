import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  List<Map<String, dynamic>> _blockedUsers = [];
  bool _isLoading = true;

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

  Future<void> _unblockUser(String id) async {
    try {
      await ApiClient.post('/chat/unblock?target_user_id=$id');
      setState(() {
        _blockedUsers.removeWhere((u) => u['blocked_user_id'] == id);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User unblocked')));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Blocked Users', style: TextStyle(color: Colors.white)),
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _blockedUsers.isEmpty
              ? const Center(child: Text('No blocked users.'))
              : ListView.builder(
                  itemCount: _blockedUsers.length,
                  itemBuilder: (context, index) {
                    final user = _blockedUsers[index];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage: user['photo'] != null ? NetworkImage(user['photo']) : null,
                        child: user['photo'] == null ? const Icon(Icons.person) : null,
                      ),
                      title: Text(user['name'] ?? 'User'),
                      trailing: TextButton(
                        onPressed: () => _unblockUser(user['blocked_user_id']),
                        child: const Text('Unblock', style: TextStyle(color: AppColors.primary)),
                      ),
                    );
                  },
                ),
    );
  }
}
