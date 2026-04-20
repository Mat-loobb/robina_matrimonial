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

class _InboxScreenState extends State<InboxScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _selectedFilter = 0;
  final Set<String> _selectedIds = {};
  bool _isSelecting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ChatProvider>().loadConversations();
    });
    _searchController.addListener(() {
      if (mounted) {
        context.read<ChatProvider>().searchQuery = _searchController.text;
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openChat(Map<String, dynamic> conv, ChatProvider cp) {
    if (_isSelecting) {
      _toggleSelect(conv['id'] ?? '');
      return;
    }
    final String convId = conv['id']?.toString() ?? '';
    cp.markConversationAsRead(convId);
    Navigator.of(context).pushNamed(AppRoutes.chat, arguments: {
      'name': conv['other_user_name'] ?? 'User',
      'userId': conv['other_user_id'] ?? '',
      'conversationId': convId,
      'photoUrl': conv['other_user_photo'] ?? '',
      'isOnline': conv['is_online'] == true,
      'lastSeen': conv['last_seen'] ?? '',
      'userCode': conv['other_user_code'] ?? '',
    });
  }

  void _toggleSelect(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _isSelecting = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _startSelect(String id) {
    setState(() {
      _isSelecting = true;
      _selectedIds.add(id);
    });
  }

  void _cancelSelect() {
    setState(() {
      _isSelecting = false;
      _selectedIds.clear();
    });
  }

  Future<void> _deleteSelected(ChatProvider cp) async {
    final ok = await ConfirmDialog.show(context,
        title: 'Delete Chats',
        message: 'Delete ${_selectedIds.length} conversation(s)?',
        confirmText: 'Delete',
        isDanger: true);
    if (ok != true) return;
    for (final id in _selectedIds.toList()) {
      try {
        await ApiClient.delete('/chat/conversations/$id');
        cp.removeConversation(id);
      } catch (_) {}
    }
    if (mounted) {
      _cancelSelect();
      showAppSnackBar(context, 'Deleted successfully');
    }
  }

  Future<void> _deleteConversation(String id, ChatProvider cp) async {
    final ok = await ConfirmDialog.show(context,
        title: 'Delete Chat',
        message: 'Delete this conversation?',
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
      final allConvs = _selectedFilter == 0
          ? cp.filteredConversations
          : cp.unreadConversations;

      return PopScope(
        canPop: !_isSelecting,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (_isSelecting) _cancelSelect();
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: _isSelecting
              ? AppBar(
            backgroundColor: AppColors.primary,
            elevation: 0,
            toolbarHeight: 60,
            leading: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: _cancelSelect,
            ),
            title: Text('${_selectedIds.length} selected',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 18)),
            actions: [
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Colors.white),
                onPressed: () => _deleteSelected(cp),
              ),
            ],
          )
              : AppBar(
            backgroundColor: AppColors.primary,
            automaticallyImplyLeading: false,
            elevation: 0,
            titleSpacing: 20,
            toolbarHeight: 60,
            title: const Text('Inbox',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.3)),
            actions: [
              Theme(
                data: Theme.of(context).copyWith(
                  hoverColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                ),
                child: PopupMenuButton<int>(
                  icon: const Icon(Icons.more_vert,
                      color: Colors.white, size: 24),
                  constraints: const BoxConstraints(maxWidth: 165),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  color: Colors.white,
                  surfaceTintColor: Colors.white,
                  elevation: 4,
                  offset: const Offset(0, 45),
                  onSelected: (val) {
                    if (val == 1) {
                      Navigator.of(context).pushNamed(AppRoutes.blockedUsers);
                    }
                    if (val == 2) {
                      Navigator.of(context).pushNamed(AppRoutes.privacyPolicy);
                    }
                    if (val == 3) {
                      Navigator.of(context).pushNamed(AppRoutes.helpSupport);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 1,
                      height: 38,
                      child: Row(
                        children: [
                          const Icon(Icons.block, color: Colors.redAccent, size: 16),
                          const SizedBox(width: 8),
                          const Text('Blocked Users', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 2,
                      height: 38,
                      child: Row(
                        children: [
                          const Icon(Icons.privacy_tip_outlined, color: Colors.blueAccent, size: 16),
                          const SizedBox(width: 8),
                          const Text('Privacy Policy', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 3,
                      height: 38,
                      child: Row(
                        children: [
                          const Icon(Icons.help_outline_rounded, color: AppColors.primary, size: 16),
                          const SizedBox(width: 8),
                          const Text('Help & Support', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              // ── Search Bar ──
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: TextField(
                    controller: _searchController,
                    style: const TextStyle(
                        color: Colors.black87, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search chats...',
                      hintStyle: TextStyle(
                          color: Colors.grey[500], fontSize: 14),
                      prefixIcon: Icon(Icons.search,
                          color: Colors.grey[400], size: 18),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                        icon: Icon(Icons.close,
                            color: Colors.grey[400], size: 16),
                        onPressed: () {
                          _searchController.clear();
                          cp.searchQuery = '';
                        },
                      )
                          : null,
                      border: InputBorder.none,
                      contentPadding:
                      const EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
              ),

              // ── Filter Chips ──
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All',
                      count: 0,
                      selected: _selectedFilter == 0,
                      onTap: () => setState(() => _selectedFilter = 0),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Unread',
                      count: cp.unreadCount,
                      selected: _selectedFilter == 1,
                      onTap: () => setState(() => _selectedFilter = 1),
                    ),
                  ],
                ),
              ),

              // ── Body ──
              Expanded(
                child: cp.isLoadingConversations
                    ? const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.primary))
                    : RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => cp.loadConversations(),
                  child: allConvs.isEmpty
                      ? _buildEmpty()
                      : ListView(
                    children: [
                      ...allConvs.map((conv) => _ChatTile(
                        conversation: conv,
                        isSelected: _selectedIds
                            .contains(conv['id']),
                        isSelecting: _isSelecting,
                        onTap: () => _openChat(conv, cp),
                        onLongPress: () =>
                            _startSelect(conv['id'] ?? ''),
                        onDelete: () =>
                            _deleteConversation(
                                conv['id'] ?? '', cp),
                      )),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
                color: AppColors.primaryLight, shape: BoxShape.circle),
            child: const Icon(Icons.chat_bubble_outline_rounded,
                size: 40, color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          const Text('No conversations yet',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87)),
          const SizedBox(height: 6),
          Text('Start chatting with someone!',
              style: TextStyle(fontSize: 13, color: Colors.grey[500])),
        ],
      ),
    );
  }
}

// ── Filter Chip ──
class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip(
      {required this.label,
        required this.count,
        required this.selected,
        required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.grey[100],
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? AppColors.primary : Colors.grey[300]!,
              width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : Colors.black87)),
            if (count > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? Colors.white : AppColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('$count',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color:
                        selected ? AppColors.primary : Colors.white)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Chat Tile ──
class _ChatTile extends StatelessWidget {
  final Map<String, dynamic> conversation;
  final VoidCallback onTap, onDelete, onLongPress;
  final bool isSelected, isSelecting;
  const _ChatTile({
    required this.conversation,
    required this.onTap,
    required this.onDelete,
    required this.onLongPress,
    required this.isSelected,
    required this.isSelecting,
  });

  String _fmt(String? s) {
    if (s == null || s.isEmpty) return '';
    try {
      final dt =
      DateTime.parse(s.endsWith('Z') ? s : '${s}Z').toLocal();
      final now = DateTime.now();
      final h =
      dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final m = dt.minute.toString().padLeft(2, '0');
      final ap = dt.hour < 12 ? 'AM' : 'PM';
      final diff = DateTime(now.year, now.month, now.day)
          .difference(DateTime(dt.year, dt.month, dt.day))
          .inDays;
      if (diff == 0) return '$h:$m $ap';
      if (diff == 1) return 'Yesterday';
      if (diff < 7) {
        const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        return days[dt.weekday - 1];
      }
      return '${dt.day}/${dt.month}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ChatProvider>();
    final c = conversation;
    final otherUid = c['other_user_id']?.toString() ?? '';
    final userStatus = cp.getUserStatus(otherUid);
    final unread = (c['unread_count'] as int?) ?? 0;
    final photo = c['other_user_photo'] ?? '';
    final userCode = c['other_user_code'] ?? '';
    final isOnline = c['is_online'] == true;
    final isActive = userStatus.isNotEmpty;
    final isBlockedByMe = cp.isBlockedByMe(otherUid);

    String subtitle = c['last_message'] ?? '';
    if (userStatus == 'typing')
      subtitle = 'typing...';
    else if (userStatus == 'recording')
      subtitle = 'recording audio...';
    else {
      if (c['last_message_type'] == 'image') subtitle = '📷 Photo';
      if (c['last_message_type'] == 'video') subtitle = '🎥 Video';
      if (c['last_message_type'] == 'audio') subtitle = '🎤 Voice Note';
    }

    return Dismissible(
      key: ValueKey(c['id']),
      direction: isSelecting
          ? DismissDirection.none
          : DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: Colors.red,
        child: const Icon(Icons.delete_outline_rounded,
            color: Colors.white, size: 28),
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
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          color: isSelected
              ? AppColors.primary.withOpacity(0.1)
              : Colors.white,
          padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              if (isSelecting) ...[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? AppColors.primary
                        : Colors.transparent,
                    border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : Colors.grey[400]!,
                        width: 2),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check,
                      color: Colors.white, size: 14)
                      : null,
                ),
              ],
              UserAvatar(
                photoUrl: photo,
                radius: 28,
                showOnline: isOnline && !isBlockedByMe,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  c['other_user_name'] ?? 'User',
                                  style: TextStyle(
                                      fontWeight: unread > 0
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      fontSize: 15,
                                      color: Colors.black87),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (userCode.isNotEmpty) ...[
                                const SizedBox(width: 5),
                                Text(userCode,
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey[400],
                                        fontWeight: FontWeight.w500)),
                              ],
                              // ✅ Blocked badge
                              if (isBlockedByMe) ...[
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                      color: Colors.red.shade50,
                                      borderRadius:
                                      BorderRadius.circular(4),
                                      border: Border.all(
                                          color: Colors.red.shade200)),
                                  child: Text('Blocked',
                                      style: TextStyle(
                                          fontSize: 9,
                                          color: Colors.red.shade400,
                                          fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _fmt(c['last_message_time'] ?? c['updated_at']),
                          style: TextStyle(
                              fontSize: 11,
                              color: unread > 0
                                  ? AppColors.primary
                                  : Colors.grey[500],
                              fontWeight: unread > 0
                                  ? FontWeight.w700
                                  : FontWeight.normal),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isBlockedByMe ? 'You blocked this user' : subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: isBlockedByMe
                                  ? Colors.red.shade300
                                  : isActive
                                  ? const Color(0xFF25D366)
                                  : (unread > 0
                                  ? Colors.black87
                                  : Colors.grey[500]),
                              fontWeight: (unread > 0 || isActive)
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              fontStyle: isActive
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                            ),
                          ),
                        ),
                        if (unread > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            constraints:
                            const BoxConstraints(minWidth: 20),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                                color: const Color(0xFF25D366),
                                borderRadius: BorderRadius.circular(10)),
                            child: Text('$unread',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
