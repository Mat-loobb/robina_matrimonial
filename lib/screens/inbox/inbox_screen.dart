import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/chat_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/api_client.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});
  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && _tabController.index == 2) {
        if (mounted) context.read<ChatProvider>().clearMissedCallsBadge();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final cp = context.read<ChatProvider>();
        cp.loadConversations();
        cp.fetchMissedCallsCount();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _openChat(Map<String, dynamic> conv, ChatProvider cp) {
    cp.markConversationAsRead(conv['id'] ?? '');

    Navigator.of(context).pushNamed(AppRoutes.chat, arguments: {
      'name': conv['other_user_name'] ?? 'User',
      'userId': conv['other_user_id'] ?? '',
      'conversationId': conv['id'] ?? '',
      'photoUrl': conv['other_user_photo'] ?? '',
      'isOnline': conv['is_online'] == true,
      'lastSeen': conv['last_seen'] ?? '',
    }).then((_) {
      if (mounted) context.read<ChatProvider>().loadConversations();
    });
  }

  Future<void> _deleteConversation(String id, ChatProvider cp) async {
    final ok = await ConfirmDialog.show(context,
        title: 'Delete Chat',
        message: 'Are you sure you want to delete this conversation?',
        confirmText: 'Delete',
        isDanger: true);
    if (ok != true) return;

    try {
      await ApiClient.delete('/chat/conversations/$id');
      if (mounted) {
        cp.removeConversation(id);
        showAppSnackBar(context, 'Chat deleted successfully');
      }
    } catch (_) {
      if (mounted) showAppSnackBar(context, 'Failed to delete chat', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ChatProvider>(builder: (context, cp, child) {
      final filtered = cp.filteredConversations;
      final unread = cp.unreadConversations;

      return Scaffold(
        backgroundColor: AppColors.white,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          automaticallyImplyLeading: false,
          elevation: 0,
          title: _isSearching
              ? TextField(
                  controller: _searchController,
                  onChanged: (v) => cp.searchQuery = v,
                  style: const TextStyle(color: Colors.white),
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Search chats...',
                    hintStyle: TextStyle(color: Colors.white70),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                )
              : const Text('Inbox',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.white)),
          actions: [
            IconButton(
                icon: Icon(_isSearching ? Icons.close : Icons.search_rounded, color: AppColors.white),
                onPressed: () {
                  setState(() {
                    _isSearching = !_isSearching;
                    if (!_isSearching) {
                      _searchController.clear();
                      cp.searchQuery = '';
                    }
                  });
                }),
            PopupMenuButton<int>(
              icon: const Icon(Icons.more_vert_rounded, color: AppColors.white),
              onSelected: (val) {
                if (val == 1) Navigator.of(context).pushNamed(AppRoutes.blockedUsers);
                if (val == 2) Navigator.of(context).pushNamed(AppRoutes.privacyPolicy);
                if (val == 3) Navigator.of(context).pushNamed(AppRoutes.settings);
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 1, child: Text('Blocked Users')),
                const PopupMenuItem(value: 2, child: Text('Privacy Policy')),
                const PopupMenuItem(value: 3, child: Text('Settings')),
              ],
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: AppColors.white,
            indicatorWeight: 3,
            labelColor: AppColors.white,
            unselectedLabelColor: Colors.white70,
            labelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.bold),
            tabs: [
              const Tab(text: 'All Chats'),
              Tab(
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Unread'),
                  if (cp.unreadCount > 0) ...[
                    const SizedBox(width: 4),
                    Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: Colors.orange, shape: BoxShape.circle),
                        child: Text('${cp.unreadCount}', style: const TextStyle(fontSize: 10, color: Colors.white))),
                  ]
                ]),
              ),
              Tab(
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Calls'),
                  if (cp.missedCallsCount > 0) ...[
                    const SizedBox(width: 4),
                    Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                        child: Text('${cp.missedCallsCount}', style: const TextStyle(fontSize: 10, color: Colors.white))),
                  ]
                ]),
              ),
            ],
          ),
        ),
        body: cp.isLoadingConversations
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildList(filtered, cp, showOnline: true),
                  _buildList(unread, cp, showOnline: false),
                  const _CallsHistoryTab(),
                ],
              ),
      );
    });
  }

  Widget _buildList(List<Map<String, dynamic>> convs, ChatProvider cp, {required bool showOnline}) {
    final onlines = showOnline
        ? cp.conversations.where((c) => c['is_online'] == true).toList()
        : <Map<String, dynamic>>[];

    if (convs.isEmpty && onlines.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.chat_bubble_outline, size: 60, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text('No conversations yet', style: TextStyle(color: Colors.grey[500], fontSize: 16)),
          ],
        )
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => cp.loadConversations(),
      child: ListView.builder(
        itemCount: convs.length + (onlines.isNotEmpty ? 1 : 0),
        itemBuilder: (_, i) {
          if (onlines.isNotEmpty && i == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 16, top: 12, bottom: 4),
                  child: Text('Online Users', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey[600])),
                ),
                SizedBox(
                  height: 90,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: onlines.length,
                    itemBuilder: (_, j) {
                      final c = onlines[j];
                      return GestureDetector(
                        onTap: () => _openChat(c, cp),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Stack(
                                children: [
                                  CircleAvatar(
                                      radius: 28,
                                      backgroundImage: c['other_user_photo'] != null && c['other_user_photo'] != ''
                                          ? NetworkImage(c['other_user_photo'])
                                          : null,
                                      backgroundColor: AppColors.primaryLight,
                                      child: (c['other_user_photo'] == null || c['other_user_photo'] == '') ? const Icon(Icons.person, color: AppColors.primary, size: 28) : null),
                                  Positioned(
                                      bottom: 0,
                                      right: 0,
                                      child: Container(
                                          width: 14,
                                          height: 14,
                                          decoration: BoxDecoration(
                                              color: Colors.greenAccent,
                                              shape: BoxShape.circle,
                                              border: Border.all(color: Colors.white, width: 2)))),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(c['other_user_name']?.split(' ')[0] ?? '', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Divider(color: Colors.grey[200], thickness: 1, height: 1),
              ],
            );
          }
          final conv = convs[onlines.isNotEmpty ? i - 1 : i];
          return _ChatTile(
            conversation: conv,
            onTap: () => _openChat(conv, cp),
            onDelete: () => _deleteConversation(conv['id'] ?? '', cp),
          );
        },
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final Map<String, dynamic> conversation;
  final VoidCallback onTap, onDelete;
  
  const _ChatTile({required this.conversation, required this.onTap, required this.onDelete});

  String _fmtTime(String? s) {
    if (s == null || s.isEmpty) return '';
    try {
      var dt = DateTime.parse(s).toLocal();
      final now = DateTime.now();
      final d = now.difference(dt);
      if (d.inDays == 0 && now.day == dt.day) {
        return '${dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour)}:${dt.minute.toString().padLeft(2, '0')} ${dt.hour < 12 ? 'AM' : 'PM'}';
      }
      if (d.inDays < 2) return 'Yesterday';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    final unread = (c['unread_count'] as int?) ?? 0;
    
    String subtitle = c['last_message'] ?? '';
    if (c['last_message_type'] == 'image') subtitle = '📷 Photo';
    if (c['last_message_type'] == 'video') subtitle = '🎥 Video';
    if (c['last_message_type'] == 'audio') subtitle = '🎤 Voice Note';

    return Dismissible(
      key: ValueKey(c['id']),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        final ok = await ConfirmDialog.show(context,
            title: 'Delete Chat',
            message: 'Are you sure you want to delete this chat?',
            confirmText: 'Delete',
            isDanger: true);
        if (ok == true) {
          onDelete();
        }
        return false;
      },
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Stack(
          children: [
            CircleAvatar(
                radius: 26,
                backgroundImage: c['other_user_photo'] != null && c['other_user_photo'] != '' ? NetworkImage(c['other_user_photo']) : null,
                backgroundColor: AppColors.primaryLight,
                child: (c['other_user_photo'] == null || c['other_user_photo'] == '') ? const Icon(Icons.person, color: AppColors.primary, size: 26) : null),
            if (c['is_online'] == true)
              Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                          color: Colors.greenAccent, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)))),
          ],
        ),
        title: Text(c['other_user_name'] ?? 'User', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: unread > 0 ? Colors.black87 : Colors.black54, fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.normal)),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(_fmtTime(c['last_message_time'] ?? c['updated_at']),
                style: TextStyle(fontSize: 12, color: unread > 0 ? AppColors.primary : Colors.grey[600], fontWeight: unread > 0 ? FontWeight.bold : FontWeight.normal)),
            if (unread > 0) ...[
              const SizedBox(height: 6),
              Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))),
            ]
          ],
        ),
      ),
    );
  }
}

class _CallsHistoryTab extends StatefulWidget {
  const _CallsHistoryTab();
  @override
  State<_CallsHistoryTab> createState() => _CallsHistoryTabState();
}

class _CallsHistoryTabState extends State<_CallsHistoryTab> {
  List<Map<String, dynamic>> _calls = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final r = await ApiClient.get('/calls/history');
      if (!mounted) return;
      final calls = List<Map<String, dynamic>>.from(r.data ?? []);
      setState(() {
        _calls = calls;
        _isLoading = false;
      });
      try {
        await ApiClient.post('/calls/mark-seen');
      } catch (_) {}
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _fmtTime(String? s) {
    if (s == null || s.isEmpty) return '';
    try {
      var dt = DateTime.parse(s).toLocal();
      final now = DateTime.now();
      if (now.difference(dt).inDays == 0 && now.day == dt.day) {
        return '${dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour)}:${dt.minute.toString().padLeft(2, '0')} ${dt.hour < 12 ? 'AM' : 'PM'}';
      }
      if (now.difference(dt).inDays < 2) return 'Yesterday, ${dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour)}:${dt.minute.toString().padLeft(2, '0')} ${dt.hour < 12 ? 'AM' : 'PM'}';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    if (_calls.isEmpty) return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.call_outlined, size: 60, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text('No call history', style: TextStyle(color: Colors.grey[500], fontSize: 16)),
        ]
      )
    );

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView.builder(
        itemCount: _calls.length,
        itemBuilder: (_, i) {
          final c = _calls[i];
          final isOut = c['is_outgoing'] == true;
          final isMissed = c['is_missed'] == true;

          return Dismissible(
            key: ValueKey(c['id']),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              color: Colors.red,
              child: const Icon(Icons.delete, color: Colors.white),
            ),
            confirmDismiss: (_) async {
              final ok = await ConfirmDialog.show(context,
                  title: 'Delete Call Record', message: 'Delete this record from history?', confirmText: 'Delete', isDanger: true);
              if (ok == true) {
                try {
                  await ApiClient.delete('/calls/${c['id']}');
                  setState(() => _calls.removeAt(i));
                } catch (_) {}
              }
              return false;
            },
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: CircleAvatar(
                  radius: 26,
                  backgroundImage: c['other_user_photo'] != null && c['other_user_photo'] != '' ? NetworkImage(c['other_user_photo']) : null,
                  backgroundColor: AppColors.primaryLight,
                  child: (c['other_user_photo'] == null || c['other_user_photo'] == '') ? const Icon(Icons.person, color: AppColors.primary, size: 26) : null),
              title: Text(c['other_user_name'] ?? 'User',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isMissed ? Colors.red : Colors.black87)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Row(
                  children: [
                    Icon(isOut ? Icons.call_made : (isMissed ? Icons.call_missed : Icons.call_received),
                        size: 16, color: isMissed ? Colors.red : (isOut ? AppColors.primary : Colors.green)),
                    const SizedBox(width: 6),
                    Text(_fmtTime(c['created_at']), style: const TextStyle(fontSize: 13, color: Colors.black54)),
                  ],
                ),
              ),
              trailing: IconButton(
                icon: Icon(c['call_type'] == 'video' ? Icons.videocam : Icons.call, color: AppColors.primary, size: 28),
                onPressed: () => Navigator.pushNamed(context, c['call_type'] == 'video' ? AppRoutes.videoCall : AppRoutes.audioCall,
                    arguments: {'name': c['other_user_name'], 'userId': c['other_user_id']}),
              ),
            ),
          );
        },
      ),
    );
  }
}
