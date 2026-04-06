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
        context.read<ChatProvider>().loadConversations();
        context.read<ChatProvider>().fetchMissedCallsCount();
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
      if (mounted) cp.loadConversations();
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
        showAppSnackBar(context, 'Chat deleted');
      }
    } catch (_) {
      if (mounted) showAppSnackBar(context, 'Failed to delete', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ChatProvider>(builder: (context, cp, _) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          automaticallyImplyLeading: false,
          elevation: 1,
          titleSpacing: 16,
          title: _isSearching
              ? TextField(
            controller: _searchController,
            onChanged: (v) => cp.searchQuery = v,
            style: const TextStyle(color: Colors.white, fontSize: 16),
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Search chats...',
              hintStyle: TextStyle(color: Colors.white60),
              border: InputBorder.none,
            ),
          )
              : const Text('Inbox',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          actions: [
            IconButton(
              icon: Icon(_isSearching ? Icons.close : Icons.search,
                  color: Colors.white, size: 24),
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchController.clear();
                    cp.searchQuery = '';
                  }
                });
              },
            ),
            PopupMenuButton<int>(
              icon: const Icon(Icons.more_vert, color: Colors.white, size: 24),
              onSelected: (val) {
                if (val == 1) Navigator.of(context).pushNamed(AppRoutes.blockedUsers);
                if (val == 2) Navigator.of(context).pushNamed(AppRoutes.settings);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 1, child: Text('Blocked Users')),
                PopupMenuItem(value: 2, child: Text('Settings')),
              ],
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white60,
            labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            tabs: [
              const Tab(text: 'All Chats'),
              Tab(
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Unread'),
                  if (cp.unreadCount > 0) ...[
                    const SizedBox(width: 4),
                    _Badge(cp.unreadCount, Colors.orange),
                  ]
                ]),
              ),
              Tab(
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Calls'),
                  if (cp.missedCallsCount > 0) ...[
                    const SizedBox(width: 4),
                    _Badge(cp.missedCallsCount, Colors.redAccent),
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
            _buildChatList(cp.filteredConversations, cp, showOnline: true),
            _buildChatList(cp.unreadConversations, cp, showOnline: false),
            const _CallsTab(),
          ],
        ),
      );
    });
  }

  Widget _buildChatList(List<Map<String, dynamic>> convs, ChatProvider cp,
      {required bool showOnline}) {
    final onlines = showOnline
        ? cp.conversations.where((c) => c['is_online'] == true).toList()
        : <Map<String, dynamic>>[];

    if (convs.isEmpty && onlines.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 12),
            Text('No conversations yet',
                style: TextStyle(color: Colors.grey[500], fontSize: 15)),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => cp.loadConversations(),
      child: ListView.builder(
        itemCount: convs.length + (onlines.isNotEmpty ? 1 : 0),
        itemBuilder: (_, i) {
          if (onlines.isNotEmpty && i == 0) {
            return _OnlineStrip(onlines: onlines, onTap: (c) => _openChat(c, cp));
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

// ── Online strip ────────────────────────────────────────────
class _OnlineStrip extends StatelessWidget {
  final List<Map<String, dynamic>> onlines;
  final void Function(Map<String, dynamic>) onTap;
  const _OnlineStrip({required this.onlines, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, top: 10, bottom: 4),
          child: Text('Online Now',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[600],
                  letterSpacing: 0.5)),
        ),
        SizedBox(
          height: 88,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            itemCount: onlines.length,
            itemBuilder: (_, j) {
              final c = onlines[j];
              final photo = c['other_user_photo'] ?? '';
              return GestureDetector(
                onTap: () => onTap(c),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundImage: photo.isNotEmpty
                                ? NetworkImage(photo.startsWith('http')
                                ? photo
                                : '${AppConstants.baseUrl}/$photo')
                                : null,
                            backgroundColor: AppColors.primaryLight,
                            child: photo.isEmpty
                                ? const Icon(Icons.person,
                                color: AppColors.primary, size: 26)
                                : null,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                  color: Colors.green,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.white, width: 2)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        (c['other_user_name'] ?? 'User').toString().split(' ')[0],
                        style: const TextStyle(fontSize: 11),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Divider(height: 1, color: Colors.grey[200]),
      ],
    );
  }
}

// ── Chat Tile ───────────────────────────────────────────────
class _ChatTile extends StatelessWidget {
  final Map<String, dynamic> conversation;
  final VoidCallback onTap, onDelete;
  const _ChatTile(
      {required this.conversation, required this.onTap, required this.onDelete});

  String _fmt(String? s) {
    if (s == null || s.isEmpty) return '';
    try {
      final dt = DateTime.parse(s).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inDays == 0 && now.day == dt.day) {
        final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
        final m = dt.minute.toString().padLeft(2, '0');
        final ap = dt.hour < 12 ? 'AM' : 'PM';
        return '$h:$m $ap';
      }
      if (diff.inDays < 2) return 'Yesterday';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    final unread = (c['unread_count'] as int?) ?? 0;
    final photo = c['other_user_photo'] ?? '';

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
            message: 'Delete this conversation?',
            confirmText: 'Delete',
            isDanger: true);
        if (ok == true) onDelete();
        return false;
      },
      child: ListTile(
        onTap: onTap,
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Stack(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundImage: photo.isNotEmpty
                  ? NetworkImage(photo.startsWith('http')
                  ? photo
                  : '${AppConstants.baseUrl}/$photo')
                  : null,
              backgroundColor: AppColors.primaryLight,
              child: photo.isEmpty
                  ? const Icon(Icons.person,
                  color: AppColors.primary, size: 26)
                  : null,
            ),
            if (c['is_online'] == true)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                      border:
                      Border.all(color: Colors.white, width: 2)),
                ),
              ),
          ],
        ),
        title: Text(
          c['other_user_name'] ?? 'User',
          style: TextStyle(
              fontWeight:
              unread > 0 ? FontWeight.bold : FontWeight.w600,
              fontSize: 15,
              color: Colors.black87),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: unread > 0 ? Colors.black87 : Colors.grey[600],
              fontWeight:
              unread > 0 ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _fmt(c['last_message_time'] ?? c['updated_at']),
              style: TextStyle(
                  fontSize: 11,
                  color: unread > 0
                      ? AppColors.primary
                      : Colors.grey[500],
                  fontWeight: unread > 0
                      ? FontWeight.bold
                      : FontWeight.normal),
            ),
            if (unread > 0) ...[
              const SizedBox(height: 4),
              _Badge(unread, AppColors.primary),
            ]
          ],
        ),
      ),
    );
  }
}

// ── Badge ───────────────────────────────────────────────────
class _Badge extends StatelessWidget {
  final int count;
  final Color color;
  const _Badge(this.count, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
      child: Text('$count',
          style: const TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }
}

// ── Calls Tab ───────────────────────────────────────────────
class _CallsTab extends StatefulWidget {
  const _CallsTab();
  @override
  State<_CallsTab> createState() => _CallsTabState();
}

class _CallsTabState extends State<_CallsTab> {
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
      setState(() {
        _calls = List<Map<String, dynamic>>.from(r.data ?? []);
        _isLoading = false;
      });
      try { await ApiClient.post('/calls/mark-seen'); } catch (_) {}
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _fmt(String? s) {
    if (s == null || s.isEmpty) return '';
    try {
      final dt = DateTime.parse(s).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final m = dt.minute.toString().padLeft(2, '0');
      final ap = dt.hour < 12 ? 'AM' : 'PM';
      if (diff.inDays == 0 && now.day == dt.day) return '$h:$m $ap';
      if (diff.inDays < 2) return 'Yesterday $h:$m $ap';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return ''; }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    if (_calls.isEmpty) {
      return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.call_outlined, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 12),
          Text('No call history', style: TextStyle(color: Colors.grey[500], fontSize: 15)),
        ]),
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView.builder(
        itemCount: _calls.length,
        itemBuilder: (_, i) {
          final c = _calls[i];
          final isOut = c['is_outgoing'] == true;
          final isMissed = c['is_missed'] == true;
          final photo = c['other_user_photo'] ?? '';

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
                  title: 'Delete Record',
                  message: 'Delete this call record?',
                  confirmText: 'Delete',
                  isDanger: true);
              if (ok == true) {
                try {
                  await ApiClient.delete('/calls/${c['id']}');
                  setState(() => _calls.removeAt(i));
                } catch (_) {}
              }
              return false;
            },
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: CircleAvatar(
                radius: 24,
                backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
                backgroundColor: AppColors.primaryLight,
                child: photo.isEmpty
                    ? const Icon(Icons.person, color: AppColors.primary, size: 24)
                    : null,
              ),
              title: Text(
                c['other_user_name'] ?? 'User',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: isMissed ? Colors.red : Colors.black87),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(children: [
                  Icon(
                    isOut
                        ? Icons.call_made
                        : (isMissed ? Icons.call_missed : Icons.call_received),
                    size: 14,
                    color: isMissed
                        ? Colors.red
                        : (isOut ? AppColors.primary : Colors.green),
                  ),
                  const SizedBox(width: 4),
                  Text(_fmt(c['created_at']),
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ]),
              ),
              trailing: IconButton(
                icon: Icon(
                    c['call_type'] == 'video' ? Icons.videocam : Icons.call,
                    color: AppColors.primary,
                    size: 26),
                onPressed: () => Navigator.pushNamed(
                  context,
                  c['call_type'] == 'video'
                      ? AppRoutes.videoCall
                      : AppRoutes.audioCall,
                  arguments: {
                    'name': c['other_user_name'],
                    'userId': c['other_user_id'],
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}