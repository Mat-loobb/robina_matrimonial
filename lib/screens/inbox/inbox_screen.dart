import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:provider/provider.dart';
import 'package:flutter_sound/flutter_sound.dart' hide PlayerState;
import 'package:permission_handler/permission_handler.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:photo_view/photo_view.dart';
import 'package:video_player/video_player.dart';
import '../../providers/chat_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/chat_service.dart';
import '../../services/storage_service.dart';
import '../../utils/api_constants.dart';
import '../../services/api_client.dart';

// ─── INBOX SCREEN ────────────────────────────────────────────────────────────
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});
  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && _tabController.index == 2) {
        if (mounted) {
          context.read<ChatProvider>().clearMissedCallsBadge();
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cp = context.read<ChatProvider>();
      cp.loadConversations();
      cp.fetchMissedCallsCount();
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
    final r = await ChatService.deleteConversation(id);
    if (r['success'] && mounted) {
      cp.removeConversation(id);
      showAppSnackBar(context, 'Conversation deleted');
    } else {
      showAppSnackBar(context, 'Failed to delete', isError: true);
    }
  }

  void _showThreeDot(BuildContext ctx) {
    final RenderBox btn = ctx.findRenderObject() as RenderBox;
    final RenderBox overlay = Navigator.of(ctx).overlay!.context.findRenderObject() as RenderBox;
    final off = btn.localToGlobal(Offset.zero, ancestor: overlay);
    showMenu(
      context: ctx, color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      position: RelativeRect.fromLTRB(off.dx, off.dy + btn.size.height, 0, 0),
      items: [
        _mi(Icons.block_rounded, 'Blocked Users', () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const BlockedUsersScreen()))),
        _mi(Icons.help_outline_rounded, 'Help & Support', () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const HelpSupportScreen()))),
        _mi(Icons.settings_outlined, 'Settings', () => Navigator.of(ctx).pushNamed(AppRoutes.settings)),
      ],
    );
  }

  PopupMenuItem<int> _mi(IconData icon, String label, VoidCallback fn) => PopupMenuItem<int>(
    onTap: fn,
    child: Row(children: [
      Icon(icon, color: AppColors.primary, size: 18),
      const SizedBox(width: 10),
      Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    return Consumer<ChatProvider>(
      builder: (context, cp, child) {
        final unreadCount = cp.unreadCount;
        final missedCallsCount = cp.missedCallsCount;
        final isConnected = cp.isConnected;
        final filtered = cp.filteredConversations;
        final unread = cp.unreadConversations;

        return Scaffold(
          backgroundColor: AppColors.white,
          appBar: AppBar(
            backgroundColor: AppColors.primary,
            automaticallyImplyLeading: false,
            elevation: 0,
            title: Row(children: [
              const Text('Inbox', style: TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.white)),
              if (unreadCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
                    child: Text('$unreadCount', style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.white))),
              ],
              const SizedBox(width: 8),
              Container(width: 7, height: 7, decoration: BoxDecoration(
                  color: isConnected ? const Color(0xFF4CAF50) : AppColors.grey400, shape: BoxShape.circle)),
            ]),
            actions: [
              Builder(builder: (ctx) => IconButton(
                  icon: const Icon(Icons.more_vert_rounded, color: AppColors.white, size: 22),
                  onPressed: () => _showThreeDot(ctx))),
            ],
          ),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: SizedBox(height: 42, child: TextField(
                controller: _searchController,
                onChanged: (v) {
                  cp.searchQuery = v;
                  // Trigger rebuild to update filtered logic
                  // Note: setState just triggers our local rebuild, which acts on cp getters
                  setState((){});
                },
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
                decoration: InputDecoration(
                    hintText: 'Search conversations...',
                    hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey400),
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.grey500, size: 18),
                    suffixIcon: cp.searchQuery.isNotEmpty ? GestureDetector(
                        onTap: () { 
                          _searchController.clear(); 
                          cp.searchQuery = ''; 
                          setState((){}); 
                        },
                        child: const Icon(Icons.close_rounded, color: AppColors.grey400, size: 16)) : null,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.grey200, width: 1.5)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                    filled: true, fillColor: AppColors.grey100),
              )),
            ),
            Container(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.grey200))),
              child: TabBar(
                controller: _tabController,
                indicatorColor: AppColors.primary, indicatorWeight: 2.5,
                labelColor: AppColors.primary, unselectedLabelColor: AppColors.grey500,
                labelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600),
                unselectedLabelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13),
                tabs: [
                  const Tab(text: 'All Chats'),
                  Tab(child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                    const Text('Unread'),
                    if (unreadCount > 0) ...[
                      const SizedBox(width: 4),
                      Container(width: 16, height: 16, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                          child: Center(child: Text('$unreadCount', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.white)))),
                    ],
                  ])),
                  Tab(child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                    const Text('Calls'),
                    if (missedCallsCount > 0) ...[
                      const SizedBox(width: 4),
                      Container(width: 16, height: 16, decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(8)),
                          child: Center(child: Text('$missedCallsCount', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.white)))),
                    ],
                  ])),
                ],
              ),
            ),
            Expanded(
              child: cp.isLoadingConversations
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                  : cp.conversations.isEmpty
                  ? const EmptyState(icon: Icons.chat_bubble_outline_rounded, title: 'No Conversations', subtitle: 'Start a conversation to see it here')
                  : TabBarView(controller: _tabController, children: [
                _buildList(filtered, cp),
                _buildList(unread, cp),
                _CallsHistoryTab(onAllSeen: () => cp.clearMissedCallsBadge()),
              ]),
            ),
          ]),
        );
      }
    );
  }

  Widget _buildList(List<Map<String, dynamic>> convs, ChatProvider cp) {
    if (convs.isEmpty) return const EmptyState(icon: Icons.chat_bubble_outline_rounded, title: 'No Conversations', subtitle: 'Start a conversation to see it here');
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: cp.loadConversations,
      child: ListView.builder(
        itemCount: convs.length,
        itemBuilder: (_, i) => _ChatTile(
          conversation: convs[i],
          onTap: () => _openChat(convs[i], cp),
          onDelete: () => _deleteConversation(convs[i]['id'] ?? '', cp),
        ),
      ),
    );
  }
}

// ─── CALLS HISTORY TAB ───────────────────────────────────────────────────────
class _CallsHistoryTab extends StatefulWidget {
  final VoidCallback? onAllSeen;
  const _CallsHistoryTab({this.onAllSeen});
  @override
  State<_CallsHistoryTab> createState() => _CallsHistoryTabState();
}

class _CallsHistoryTabState extends State<_CallsHistoryTab> {
  List<Map<String, dynamic>> _calls = [];
  bool _isLoading = true;
  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final r = await ApiClient.get('/calls/history');
      if (!mounted) return;
      final calls = List<Map<String, dynamic>>.from(r.data ?? []);
      // Get unseen missed call IDs to mark on backend
      final unseenIds = calls
          .where((c) => c['status'] == 'missed' && c['is_outgoing'] == false && (c['is_seen'] == false || c['is_seen'] == null))
          .map((c) => c['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      setState(() {
        _calls = calls.map((c) {
          if (c['status'] == 'missed' && c['is_outgoing'] == false && (c['is_seen'] == false || c['is_seen'] == null)) {
            return {...c, 'is_seen': true};
          }
          return c;
        }).toList();
        _isLoading = false;
      });
      // Mark as seen on backend
      if (unseenIds.isNotEmpty) {
        try {
          await ApiClient.post('/calls/mark-seen', data: {'call_ids': unseenIds});
        } catch (_) {}
      }
      widget.onAllSeen?.call();
    } catch (_) { if (mounted) setState(() => _isLoading = false); }
  }

  String _fmtTime(String? s) {
    if (s == null) return '';
    try {
      var dt = DateTime.parse(s);
      if (!s.contains('Z') && !s.contains('+')) dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second).toLocal();
      else dt = dt.toLocal();
      final now = DateTime.now(); final d = now.difference(dt);
      if (d.inMinutes < 1) return 'Just now';
      if (d.inHours < 1) return '${d.inMinutes}m ago';
      if (d.inDays < 1) { final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour); return '${h.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')} ${dt.hour < 12 ? 'AM' : 'PM'}'; }
      if (d.inDays == 1) return 'Yesterday';
      if (d.inDays < 7) return '${d.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return ''; }
  }

  String _fmtDur(dynamic s) {
    if (s == null) return '';
    final sec = int.tryParse(s.toString()) ?? 0;
    if (sec == 0) return '';
    final m = sec ~/ 60; final r = sec % 60;
    return m == 0 ? '${sec}s' : '${m}m ${r}s';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    if (_calls.isEmpty) return const EmptyState(icon: Icons.call_outlined, title: 'No Call History', subtitle: 'Your call history will appear here');
    return RefreshIndicator(
      color: AppColors.primary, onRefresh: _load,
      child: ListView.builder(
        itemCount: _calls.length,
        itemBuilder: (_, i) {
          final c = _calls[i];
          final isOut = c['is_outgoing'] == true;
          final isMissed = c['status'] == 'missed' && !isOut;
          final type = c['call_type'] ?? 'audio';
          final name = c['other_user_name'] ?? 'User';
          final uid = c['other_user_id'] ?? '';
          final photo = c['other_user_photo'];
          final statusColor = isMissed ? AppColors.error : isOut ? AppColors.primary : AppColors.success;
          final dirIcon = isMissed ? Icons.call_missed_rounded : isOut ? Icons.call_made_rounded : Icons.call_received_rounded;
          final dur = _fmtDur(c['duration_seconds']);
          return GestureDetector(
            onLongPress: () {
              // Long press to delete call from history
              showModalBottomSheet(
                context: context,
                backgroundColor: AppColors.white,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                builder: (_) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 12),
                        decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                      leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                      title: const Text('Delete from History', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.error)),
                      onTap: () async {
                        Navigator.pop(context);
                        setState(() => _calls.removeAt(i));
                        try {
                          await ApiClient.delete('/calls/${c['id']}');
                        } catch (_) {}
                        // FIX: Update parent count after delete
                        final remaining = _calls.where((call) =>
                        call['status'] == 'missed' &&
                            call['is_outgoing'] == false &&
                            (call['is_seen'] == false || call['is_seen'] == null)).length;
                        if (remaining == 0) widget.onAllSeen?.call();
                      },
                    ),
                    const SizedBox(height: 8),
                  ]),
                ),
              );
            },
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: Stack(children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.primaryLight,
                  child: ClipOval(
                    child: SizedBox(
                      width: 48, height: 48,
                      child: photo != null && photo.toString().isNotEmpty 
                          ? Image.network(photo, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Center(child: Text(name[0].toUpperCase(), style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary))))
                          : Center(child: Text(name[0].toUpperCase(), style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary))),
                    ),
                  ),
                ),
                Positioned(bottom: 0, right: 0, child: Container(width: 18, height: 18,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle, border: Border.all(color: AppColors.white, width: 1.5)),
                    child: Icon(type == 'video' ? Icons.videocam_rounded : Icons.call_rounded, size: 9, color: Colors.white))),
              ]),
              title: Text(name, style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: isMissed ? AppColors.error : AppColors.black)),
              subtitle: Row(children: [
                Icon(dirIcon, size: 13, color: statusColor),
                const SizedBox(width: 4),
                Text(isMissed ? 'Missed ${type == 'video' ? 'Video' : 'Audio'} Call' : isOut ? 'Outgoing ${type == 'video' ? 'Video' : 'Audio'} Call' : 'Incoming ${type == 'video' ? 'Video' : 'Audio'} Call',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: isMissed ? AppColors.error : AppColors.grey500)),
                if (dur.isNotEmpty) ...[
                  const Text(' · ', style: TextStyle(color: AppColors.grey400)),
                  Text(dur, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500)),
                ],
              ]),
              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(_fmtTime(c['created_at']), style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: isMissed ? AppColors.error : AppColors.grey400, fontWeight: isMissed ? FontWeight.w600 : FontWeight.w400)),
                const SizedBox(height: 4),
                GestureDetector(
                    onTap: () => Navigator.of(context).pushNamed(type == 'video' ? AppRoutes.videoCall : AppRoutes.audioCall, arguments: {'name': name, 'userId': uid}),
                    child: Container(padding: const EdgeInsets.all(6), decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
                        child: Icon(type == 'video' ? Icons.videocam_rounded : Icons.call_rounded, size: 14, color: AppColors.primary))),
              ]),
            ),
          );
        },
      ),
    );
  }
}

// ─── CHAT TILE ───────────────────────────────────────────────────────────────
class _ChatTile extends StatelessWidget {
  final Map<String, dynamic> conversation;
  final VoidCallback onTap, onDelete;
  const _ChatTile({required this.conversation, required this.onTap, required this.onDelete});

  String _fmtTime(String? s) {
    if (s == null) return '';
    try {
      var dt = DateTime.parse(s);
      if (!s.contains('Z') && !s.contains('+')) dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second).toLocal();
      else dt = dt.toLocal();
      final now = DateTime.now(); final d = now.difference(dt);
      if (d.inSeconds < 60) return 'Just now';
      if (d.inMinutes < 60) return '${d.inMinutes}m ago';
      if (d.inHours < 24) { final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour); return '${h.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')} ${dt.hour < 12 ? 'AM' : 'PM'}'; }
      if (d.inDays == 1) return 'Yesterday';
      if (d.inDays < 7) return '${d.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return ''; }
  }

  void _showOptions(BuildContext context) {
    final c = conversation;
    showModalBottomSheet(
      context: context, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 12),
              decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(children: [
                CircleAvatar(radius: 20, backgroundColor: AppColors.primaryLight,
                    child: Text((c['other_user_name'] ?? 'U')[0].toUpperCase(), style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary))),
                const SizedBox(width: 10),
                Text(c['other_user_name'] ?? 'User', style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.black)),
              ])),
          const Divider(color: AppColors.grey200),
          _t(Icons.delete_outline_rounded, 'Delete Conversation', AppColors.error, () { Navigator.pop(context); onDelete(); }),
          _t(Icons.block_rounded, 'Block User', AppColors.error, () { Navigator.pop(context); showAppSnackBar(context, '${c['other_user_name']} blocked'); }),
          _t(Icons.notifications_off_outlined, 'Mute Notifications', null, () { Navigator.pop(context); showAppSnackBar(context, '${c['other_user_name']} muted'); }),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Widget _t(IconData icon, String label, Color? color, VoidCallback fn) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    leading: Icon(icon, color: color ?? AppColors.primary, size: 20),
    title: Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: color ?? AppColors.black)),
    onTap: fn,
  );

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    final name = c['other_user_name'] ?? 'User';
    final lastMsg = c['last_message'] ?? c['last_message_text'] ?? c['last_message_content'] ?? c['message'] ?? '';
    final unread = c['unread_count'] ?? 0;
    final photoUrl = c['other_user_photo'];
    final isOnline = c['is_online'] == true;
    final time = _fmtTime(c['last_message_time'] ?? c['updated_at'] ?? c['last_activity'] ?? c['created_at']);
    final hasUnread = unread > 0;
    return GestureDetector(
      onTap: onTap,
      onLongPress: () => _showOptions(context),
      child: Container(
        color: AppColors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          Stack(children: [
            CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primaryLight,
                child: ClipOval(
                  child: SizedBox(
                    width: 48, height: 48,
                    child: photoUrl != null && photoUrl.toString().isNotEmpty
                        ? Image.network(photoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Center(child: Text(name[0].toUpperCase(), style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary))))
                        : Center(child: Text(name[0].toUpperCase(), style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary))),
                  ),
                ),
            ),
            if (isOnline) Positioned(bottom: 1, right: 1, child: Container(width: 11, height: 11,
                decoration: BoxDecoration(color: const Color(0xFF4CAF50), shape: BoxShape.circle, border: Border.all(color: AppColors.white, width: 1.5)))),
          ]),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(name, style: TextStyle(fontFamily: 'Inter', fontSize: 13,
                  fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w500, color: AppColors.black))),
              Text(time, style: TextStyle(fontFamily: 'Inter', fontSize: 11,
                  color: hasUnread ? AppColors.primary : AppColors.grey400,
                  fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w400)),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              Expanded(child: Text(lastMsg.isEmpty ? 'Tap to start chatting' : lastMsg,
                  style: TextStyle(fontFamily: 'Inter', fontSize: 12,
                      color: hasUnread ? AppColors.black : AppColors.grey500,
                      fontWeight: hasUnread ? FontWeight.w500 : FontWeight.w400),
                  overflow: TextOverflow.ellipsis, maxLines: 1)),
              if (hasUnread) Container(width: 18, height: 18, margin: const EdgeInsets.only(left: 6),
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: Center(child: Text('$unread', style: const TextStyle(fontFamily: 'Inter', fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.white)))),
            ]),
          ])),
        ]),
      ),
    );
  }
}

// ─── CHAT SCREEN ─────────────────────────────────────────────────────────────
class ChatScreen extends StatefulWidget {
  // These can be passed directly OR via route arguments
  final String name, userId, conversationId, photoUrl;
  final bool isBlocked, isOnline;
  final String lastSeen;
  const ChatScreen({super.key, this.name = 'User', this.userId = '', this.conversationId = '', this.photoUrl = '', this.isBlocked = false, this.isOnline = false, this.lastSeen = ''});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  List<Map<String, dynamic>> _msgs = [];
  bool _isLoading = true, _isBlocked = false;
  String? _myId;
  String _convId = '';

  // Route args — self-read so photoUrl always works
  String _name = '';
  String _userId = '';
  String _photoUrl = '';
  bool _argsRead = false;

  static const int _freeLimit = 5;
  int _sentToday = 0;
  bool _isPremium = false;
  DateTime? _resetTime;

  StreamSubscription? _wsSub;

  bool _otherOnline = false;
  String? _otherLastSeen;
  bool _otherInChat = false;
  bool _otherTyping = false;
  bool _otherRecording = false;
  Timer? _typingTimer;

  bool _showScrollBtn = false;
  Map<String, dynamic>? _quotedMsg;
  bool _showMediaBar = false;
  bool _isRecording = false;
  bool _isMuted = false;
  Duration _recordingDuration = Duration.zero;
  Timer? _recordingTimer;
  FlutterSoundRecorder? _audioRecorder;
  late ChatProvider _chatProvider;

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _chatProvider = context.read<ChatProvider>();
    _audioRecorder = FlutterSoundRecorder();
    _isBlocked = widget.isBlocked;
    _convId = widget.conversationId;
    _otherOnline = widget.isOnline;
    _otherLastSeen = widget.lastSeen.isNotEmpty ? widget.lastSeen : null;
    _name = widget.name;
    _userId = widget.userId;
    _photoUrl = widget.photoUrl;

    _scrollCtrl.addListener(() {
      if (!_scrollCtrl.hasClients) return;
      final atBottom = _scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 120;
      // Show button when NOT at bottom, hide when AT bottom
      if (_showScrollBtn == atBottom) {
        setState(() => _showScrollBtn = !atBottom);
      }
    });
    _msgCtrl.addListener(_onTextChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_argsRead) {
      _argsRead = true;
      // Read route arguments — overrides constructor params if present
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map) {
        final n = args['name']?.toString() ?? '';
        final u = args['userId']?.toString() ?? '';
        final p = args['photoUrl']?.toString() ?? '';
        final c = args['conversationId']?.toString() ?? '';
        final o = args['isOnline'] == true;
        final ls = args['lastSeen']?.toString() ?? '';
        if (n.isNotEmpty) _name = n;
        if (u.isNotEmpty) _userId = u;
        if (p.isNotEmpty) _photoUrl = p;
        if (c.isNotEmpty) _convId = c;
        if (o) _otherOnline = true;
        if (ls.isNotEmpty) _otherLastSeen = ls;
      }
      _init();
    }
  }

  void _onTextChanged() {
    _sendWs({'type': 'typing', 'conversation_id': _convId, 'user_id': _myId});
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 3), () {
      _sendWs({'type': 'stop_typing', 'conversation_id': _convId, 'user_id': _myId});
    });
  }

  Future<void> _init() async {
    _myId = await StorageService.getUserId();
    if (_convId.isEmpty && _userId.isNotEmpty) {
      final id = await _findConvId(_userId);
      if (id != null && mounted) setState(() => _convId = id);
    }
    await _loadMsgs();
    if (mounted) context.read<ChatProvider>().setActiveConversation(_convId);
    _connectWs();
    _checkPremium();
  }

  Future<String?> _findConvId(String uid) async {
    try {
      final r = await ChatService.getConversations();
      if (r['success']) {
        final list = List<Map<String, dynamic>>.from(r['data'] ?? []);
        final found = list.firstWhere((c) => c['other_user_id']?.toString() == uid, orElse: () => {});
        return found.isNotEmpty ? found['id']?.toString() : null;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _checkPremium() async {
    try {
      final r = await ApiClient.get(ApiConstants.mySubscription);
      if (mounted) setState(() => _isPremium = r.data['is_premium'] ?? false);
    } catch (_) {}
  }

  Future<void> _loadMsgs() async {
    if (_convId.isEmpty) { setState(() => _isLoading = false); return; }
    final r = await ChatService.getMessages(_convId);
    if (!mounted) return;
    if (r['success']) {
      final msgs = List<Map<String, dynamic>>.from(r['data'] ?? []);
      // Also fetch live status (non-blocking)
      _fetchOtherStatus();
      final today = DateTime.now();
      final todayMsgs = msgs.where((m) {
        if (m['sender_id']?.toString() != _myId) return false;
        try {
          var dt = DateTime.parse(m['created_at'] ?? '');
          if (!m['created_at'].toString().contains('Z') && !m['created_at'].toString().contains('+')) dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second).toLocal();
          else dt = dt.toLocal();
          return dt.year == today.year && dt.month == today.month && dt.day == today.day;
        } catch (_) { return false; }
      }).toList();
      setState(() {
        _msgs = msgs.map((m) {
          final seen = m['is_seen'] == true;
          return {
            ...m,
            // ✅ IDs ko hamesha String mein store karo — backend int ya string bheje
            'id': m['id']?.toString(),
            'sender_id': m['sender_id']?.toString(),
            'is_delivered': seen || _otherOnline,
            'media_url': m['media_url'],
            'media_type': m['media_type'],
            'media_thumbnail': m['media_thumbnail'],
          };
        }).toList();
        _sentToday = todayMsgs.length;
        _isLoading = false;
      });
      if (todayMsgs.isNotEmpty) {
        try { _resetTime = DateTime.parse(todayMsgs.last['created_at'] ?? '').toLocal().add(const Duration(hours: 24)); } catch (_) {}
      }
      // Scroll to latest message
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(animate: false));
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchOtherStatus() async {
    try {
      final r = await ApiClient.get('/users/$_userId/status');
      if (mounted) setState(() {
        _otherOnline = r.data['is_online'] ?? _otherOnline;
        _otherLastSeen = r.data['last_seen'] ?? _otherLastSeen;
      });
    } catch (_) {}
  }

  void _connectWs() {
    final cp = context.read<ChatProvider>();
    // Subscribe first, then announce join so server responses are not missed
    _wsSub = cp.wsEvents.listen((msg) {
      if (!mounted) return;
      try {
        final type = msg['type'] as String? ?? '';
        if (type == 'new_message') {
          // ✅ toString() — backend int ya string dono handle karo
          final sid = msg['sender_id']?.toString() ?? '';
          final cid = msg['conversation_id']?.toString() ?? '';
          final relevant = _convId.isNotEmpty
              ? cid == _convId
              : (sid == _userId || sid == _myId);
          if (relevant) {
            if (_convId.isEmpty && cid.isNotEmpty) setState(() => _convId = cid);
            setState(() {
              _msgs.add({
                'id': msg['id']?.toString(),
                'sender_id': sid,
                'content': msg['content'] ?? msg['message'] ?? msg['text'] ?? '',
                'media_url': msg['media_url'],
                'media_type': msg['media_type'],
                'media_thumbnail': msg['media_thumbnail'],
                'is_seen': sid == _myId && _otherInChat,
                'is_delivered': sid == _myId && (_otherOnline || _otherInChat),
                'created_at': msg['created_at'],
                'quote_content': msg['quote_content'],
                'quote_sender': msg['quote_sender'],
              });
              if (sid == _myId) _sentToday++;
              if (sid != _myId) { _otherTyping = false; _otherRecording = false; }
            });
            _scrollToBottom();
            if (sid != _myId && msg['id'] != null) {
              _sendWs({'type': 'seen', 'message_id': msg['id']?.toString()});
            }
            cp.markConversationAsRead(_convId);
          }
        } else if (type == 'message_seen') {
          final id = msg['message_id']?.toString();
          setState(() {
            final i = _msgs.indexWhere((m) => m['id']?.toString() == id);
            if (i != -1) { _msgs[i]['is_seen'] = true; _msgs[i]['is_delivered'] = true; }
          });
        } else if (type == 'message_delivered') {
          final id = msg['message_id']?.toString();
          setState(() {
            final i = _msgs.indexWhere((m) => m['id']?.toString() == id);
            if (i != -1) _msgs[i]['is_delivered'] = true;
          });
        } else if (type == 'user_online') {
          if (msg['user_id']?.toString() == _userId) {
            setState(() {
              _otherOnline = true;
              _otherInChat = msg['in_conversation'] == true;
              for (var i = 0; i < _msgs.length; i++) {
                if (_msgs[i]['sender_id']?.toString() == _myId) _msgs[i]['is_delivered'] = true;
              }
            });
          }
        } else if (type == 'user_offline') {
          if (msg['user_id']?.toString() == _userId) {
            setState(() { _otherOnline = false; _otherLastSeen = msg['last_seen']; _otherInChat = false; _otherTyping = false; _otherRecording = false; });
          }
        } else if (type == 'user_in_chat') {
          if (msg['user_id']?.toString() == _userId &&
              msg['conversation_id']?.toString() == _convId) {
            setState(() {
              _otherInChat = true;
              for (var i = 0; i < _msgs.length; i++) {
                if (_msgs[i]['sender_id']?.toString() == _myId) {
                  _msgs[i]['is_seen'] = true;
                  _msgs[i]['is_delivered'] = true;
                }
              }
            });
          }
        } else if (type == 'user_left_chat') {
          if (msg['user_id']?.toString() == _userId) setState(() => _otherInChat = false);
        } else if (type == 'typing') {
          if (msg['user_id']?.toString() == _userId) {
            setState(() { _otherTyping = true; _otherRecording = false; });
          }
        } else if (type == 'stop_typing') {
          if (msg['user_id']?.toString() == _userId) setState(() => _otherTyping = false);
        } else if (type == 'recording') {
          if (msg['user_id']?.toString() == _userId) {
            setState(() { _otherRecording = true; _otherTyping = false; });
          }
        } else if (type == 'stop_recording') {
          if (msg['user_id']?.toString() == _userId) setState(() => _otherRecording = false);
        } else if (type == 'message_deleted') {
          final id = msg['message_id']?.toString();
          final forAll = msg['for_everyone'] == true;
          setState(() {
            final i = _msgs.indexWhere((m) => m['id']?.toString() == id);
            if (i != -1) {
              if (forAll) _msgs[i]['content'] = '__deleted__';
              else _msgs.removeAt(i);
            }
          });
        }
      } catch (_) {}
    });
    // Send join after listener is active so immediate server responses are captured
    if (_convId.isNotEmpty) {
      _sendWs({'type': 'join_conversation', 'conversation_id': _convId, 'user_id': _myId});
    }
  }

  void _sendWs(Map<String, dynamic> d) { _chatProvider.sendWsMessage(d); }

  bool get _canSend {
    if (_isPremium) return true;
    if (_sentToday < _freeLimit) return true;
    if (_resetTime != null && DateTime.now().isAfter(_resetTime!)) { _sentToday = 0; _resetTime = null; return true; }
    return false;
  }

  String get _resetText {
    if (_resetTime == null) return '';
    final d = _resetTime!.difference(DateTime.now());
    if (d.isNegative) return '';
    return d.inHours > 0 ? '${d.inHours}h ${d.inMinutes % 60}m mein' : '${d.inMinutes}m mein';
  }

  Future<void> _send() async {
    final content = _msgCtrl.text.trim();
    if (content.isEmpty || _isBlocked) return;
    if (!_canSend) { _showPremiumSheet(); return; }
    _msgCtrl.clear();
    _typingTimer?.cancel();
    _sendWs({'type': 'stop_typing', 'conversation_id': _convId});
    final quoted = _quotedMsg;
    if (mounted) setState(() => _quotedMsg = null);
    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    setState(() {
      _msgs.add({
        'id': tempId, 'sender_id': _myId, 'content': content,
        'is_seen': _otherInChat, 'is_delivered': _otherOnline || _otherInChat,
        'created_at': DateTime.now().toIso8601String(),
        if (quoted != null) 'quote_content': quoted['content'],
        if (quoted != null) 'quote_sender': quoted['sender_id'] == _myId ? 'You' : _name,
      });
      _sentToday++;
    });
    _scrollToBottom();
    final r = await ChatService.sendMessage(receiverId: _userId, content: content);
    if (!mounted) return;
    if (r['success']) {
      final data = r['data'];
      if (_convId.isEmpty && data['conversation_id'] != null) setState(() => _convId = data['conversation_id']);
      if (_sentToday == 1) _resetTime = DateTime.now().add(const Duration(hours: 24));
      setState(() {
        final i = _msgs.indexWhere((m) => m['id'] == tempId);
        if (i != -1) { _msgs[i]['id'] = data['id']; _msgs[i]['created_at'] = data['created_at']; }
      });
    } else {
      setState(() => _msgs.removeWhere((m) => m['id'] == tempId));
      showAppSnackBar(context, 'Failed to send message', isError: true);
    }
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        if (animate) {
          _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
        } else {
          _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
        }
      }
    });
  }

  // Header status text — typing > recording > online > last seen
  String _statusText() {
    if (_otherTyping) return 'typing...';
    if (_otherRecording) return 'recording...';
    if (_otherOnline) return 'Online';
    return _fmtLastSeen(_otherLastSeen);
  }

  String _fmtLastSeen(String? s) {
    if (s == null || s.isEmpty) return 'Offline';
    try {
      var dt = DateTime.parse(s);
      if (!s.contains('Z') && !s.contains('+')) dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second).toLocal();
      else dt = dt.toLocal();
      final now = DateTime.now(); final d = now.difference(dt);
      if (d.inSeconds < 60) return 'last seen just now';
      if (d.inMinutes < 60) return 'last seen ${d.inMinutes}m ago';
      if (d.inHours < 24) { final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour); return 'last seen ${h.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')} ${dt.hour < 12 ? 'AM' : 'PM'}'; }
      if (d.inDays == 1) return 'last seen yesterday';
      return 'last seen ${d.inDays}d ago';
    } catch (_) { return 'Offline'; }
  }

  String _fmtTime(String? s) {
    if (s == null) return '';
    try {
      var dt = DateTime.parse(s);
      if (!s.contains('Z') && !s.contains('+')) dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second).toLocal();
      else dt = dt.toLocal();
      final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      return '${h.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')} ${dt.hour < 12 ? 'AM' : 'PM'}';
    } catch (_) { return ''; }
  }

  // 3-dots popup from top right — NO view profile option
  void _showChatOptions(BuildContext ctx) {
    final RenderBox btn = ctx.findRenderObject() as RenderBox;
    final RenderBox overlay = Navigator.of(ctx).overlay!.context.findRenderObject() as RenderBox;
    final pos = btn.localToGlobal(Offset.zero, ancestor: overlay);
    showMenu(
      context: ctx, color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      position: RelativeRect.fromLTRB(pos.dx, pos.dy + btn.size.height, 0, 0),
      items: [
        // Share profile — real share popup
        _mItem(ctx, Icons.share_outlined, 'Share Profile', null, () {
          Share.share('Check out $_name\'s profile on Robina Matrimonial!\nhttps://robina.app/profile/$_userId', subject: '$_name on Robina');
        }),
        // Mute / Unmute toggle
        _mItem(ctx, _isMuted ? Icons.notifications_rounded : Icons.notifications_off_outlined, _isMuted ? 'Unmute' : 'Mute', null, () {
          setState(() => _isMuted = !_isMuted);
          showAppSnackBar(ctx, _isMuted ? '$_name muted' : '$_name unmuted');
        }),
        _mItem(ctx, _isBlocked ? Icons.check_circle_outline : Icons.block_rounded, _isBlocked ? 'Unblock' : 'Block User', _isBlocked ? AppColors.success : AppColors.error, () {
          setState(() => _isBlocked = !_isBlocked);
          showAppSnackBar(ctx, _isBlocked ? '$_name blocked' : '$_name unblocked');
        }),
        _mItem(ctx, Icons.flag_outlined, 'Report', AppColors.error, () => _showReport()),
        _mItem(ctx, Icons.delete_outline_rounded, 'Clear Chat', AppColors.error, () async {
          final ok = await ConfirmDialog.show(ctx, title: 'Clear Chat', message: 'Delete all messages?', confirmText: 'Clear', isDanger: true);
          if (ok == true) setState(() => _msgs.clear());
        }),
      ],
    );
  }

  PopupMenuItem<int> _mItem(BuildContext ctx, IconData icon, String label, Color? color, VoidCallback fn) => PopupMenuItem<int>(
    onTap: fn,
    child: Row(children: [
      Icon(icon, color: color ?? AppColors.primary, size: 18),
      const SizedBox(width: 10),
      Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: color ?? AppColors.black)),
    ]),
  );

  void _showCallOptions(BuildContext ctx) {
    final RenderBox btn = ctx.findRenderObject() as RenderBox;
    final RenderBox overlay = Navigator.of(ctx).overlay!.context.findRenderObject() as RenderBox;
    final pos = btn.localToGlobal(Offset.zero, ancestor: overlay);
    showMenu(
      context: ctx, color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      position: RelativeRect.fromLTRB(pos.dx, pos.dy + btn.size.height, 0, 0),
      items: [
        _mItem(ctx, Icons.call_outlined, 'Audio Call', null, () => Navigator.of(ctx).pushNamed(AppRoutes.audioCall, arguments: {'name': _name, 'userId': _userId})),
        _mItem(ctx, Icons.videocam_outlined, 'Video Call', null, () => Navigator.of(ctx).pushNamed(AppRoutes.videoCall, arguments: {'name': _name, 'userId': _userId})),
      ],
    );
  }

  // Long press message — delete options
  void _showDeleteOptions(BuildContext ctx, Map<String, dynamic> msg, int index) {
    final isMe = msg['sender_id'] == _myId;
    showModalBottomSheet(
      context: ctx, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 12),
              decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
          // Quote reply option
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: const Icon(Icons.reply_rounded, color: AppColors.primary, size: 20),
            title: const Text('Reply', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.black)),
            onTap: () { Navigator.pop(ctx); setState(() => _quotedMsg = msg); },
          ),
          // Copy
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: const Icon(Icons.copy_rounded, color: AppColors.primary, size: 20),
            title: const Text('Copy', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.black)),
            onTap: () { Navigator.pop(ctx); Clipboard.setData(ClipboardData(text: msg['content'] ?? '')); showAppSnackBar(ctx, 'Copied'); },
          ),
          // Delete for me
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
            title: const Text('Delete for Me', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.error)),
            onTap: () {
              Navigator.pop(ctx);
              setState(() => _msgs.removeAt(index));
              _sendWs({'type': 'delete_message', 'message_id': msg['id'], 'for_everyone': false});
            },
          ),
          // Delete for everyone — only my msgs
          if (isMe) ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: const Icon(Icons.delete_sweep_rounded, color: AppColors.error, size: 20),
            title: const Text('Delete for Everyone', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.error)),
            onTap: () {
              Navigator.pop(ctx);
              setState(() => _msgs[index]['content'] = '__deleted__');
              _sendWs({'type': 'delete_message', 'message_id': msg['id'], 'for_everyone': true});
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _showPremiumSheet() {
    showModalBottomSheet(
      context: context, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).padding.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
          Container(width: 60, height: 60, decoration: BoxDecoration(color: const Color(0xFFD4AF37).withOpacity(0.15), shape: BoxShape.circle),
              child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFD4AF37), size: 30)),
          const SizedBox(height: 14),
          const Text('Message Limit Reached', style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.black)),
          const SizedBox(height: 8),
          Text(_resetText.isNotEmpty ? 'Aapne 5 free messages use kar liye. $_resetText reset. Premium pe unlimited!' : 'Aapne 5 free messages use kar liye. Premium pe unlimited!',
              textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey600, height: 1.5)),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, height: 46,
              child: ElevatedButton.icon(
                  onPressed: () { Navigator.pop(context); Navigator.of(context).pushNamed(AppRoutes.premium); },
                  icon: const Icon(Icons.workspace_premium_rounded, color: AppColors.white, size: 18),
                  label: const Text('Go Premium', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white)),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))))),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, height: 44,
              child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.grey300, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  child: const Text('Maybe Later', style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: AppColors.grey600)))),
        ]),
      ),
    );
  }

  void _showReport() {
    String sel = '';
    final reasons = ['Inappropriate behavior', 'Fake profile', 'Harassment', 'Spam', 'Other'];
    showModalBottomSheet(
      context: context, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => StatefulBuilder(builder: (ctx, ss) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).padding.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
          const Text('Report User', style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.black)),
          const SizedBox(height: 16),
          ...reasons.map((r) => GestureDetector(
            onTap: () => ss(() => sel = r),
            child: Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(color: sel == r ? AppColors.primaryLight : AppColors.white,
                    border: Border.all(color: sel == r ? AppColors.primary : AppColors.grey200, width: 1.5), borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Expanded(child: Text(r, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: sel == r ? AppColors.primary : AppColors.black, fontWeight: sel == r ? FontWeight.w600 : FontWeight.w400))),
                  if (sel == r) const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 18),
                ])),
          )).toList(),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, height: 44,
              child: ElevatedButton(
                  onPressed: sel.isEmpty ? null : () { Navigator.pop(context); showAppSnackBar(context, 'Report submitted. We will review it.'); },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, disabledBackgroundColor: AppColors.grey300, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  child: const Text('Submit Report', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white)))),
        ]),
      )),
    );
  }

  // ─── AUDIO RECORDING ───────────────────────────────────
  Future<void> _startRecording() async {
    try {
      // Permission check first
      final status = await Permission.microphone.request();
      if (!status.isGranted) {
        if (mounted) showAppSnackBar(context, 'Microphone permission required', isError: true);
        return;
      }
      await _audioRecorder?.openRecorder();
      final dir = Directory.systemTemp;
      final path = '${dir.path}/audio_${DateTime.now().millisecondsSinceEpoch}.aac';
      await _audioRecorder?.startRecorder(
        toFile: path,
        codec: Codec.aacADTS,
      );
      setState(() {
        _isRecording = true;
        _recordingDuration = Duration.zero;
      });
      _sendWs({'type': 'recording', 'conversation_id': _convId, 'user_id': _myId});
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordingDuration += const Duration(seconds: 1));
      });
    } catch (e) {
      showAppSnackBar(context, 'Could not start recording', isError: true);
    }
  }

  Future<void> _stopAndSendRecording() async {
    try {
      _recordingTimer?.cancel();
      final path = await _audioRecorder?.stopRecorder();
      await _audioRecorder?.closeRecorder();
      _sendWs({'type': 'stop_recording', 'conversation_id': _convId, 'user_id': _myId});
      final dur = _recordingDuration;
      setState(() { _isRecording = false; _recordingDuration = Duration.zero; });
      if (path != null && dur.inSeconds >= 1) {
        _sendMediaFile(path, 'audio');
      }
    } catch (_) {
      setState(() { _isRecording = false; _recordingDuration = Duration.zero; });
    }
  }

  Future<void> _cancelRecording() async {
    try {
      _recordingTimer?.cancel();
      await _audioRecorder?.stopRecorder();
      await _audioRecorder?.closeRecorder();
      _sendWs({'type': 'stop_recording', 'conversation_id': _convId, 'user_id': _myId});
      setState(() { _isRecording = false; _recordingDuration = Duration.zero; });
    } catch (_) {
      setState(() { _isRecording = false; _recordingDuration = Duration.zero; });
    }
  }

  String _fmtRecordDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _toggleMediaBar() => setState(() => _showMediaBar = !_showMediaBar);

  Future<void> _pickImage(ImageSource source) async {
    setState(() => _showMediaBar = false);
    try {
      final f = await _picker.pickImage(source: source, imageQuality: 80);
      if (f == null || !mounted) return;
      _sendMediaFile(f.path, 'image');
    } catch (_) { showAppSnackBar(context, 'Could not pick image', isError: true); }
  }

  Future<void> _pickVideo() async {
    setState(() => _showMediaBar = false);
    try {
      final f = await _picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 5));
      if (f == null || !mounted) return;
      _sendMediaFile(f.path, 'video');
    } catch (_) { showAppSnackBar(context, 'Could not pick video', isError: true); }
  }

  Future<void> _sendMediaFile(String path, String type) async {
    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    setState(() {
      _msgs.add({'id': tempId, 'sender_id': _myId, 'content': type == 'image' ? '📷 Image' : '🎥 Video',
        'media_path': path, 'media_type': type, 'is_seen': false, 'is_delivered': false, 'created_at': DateTime.now().toIso8601String()});
    });
    _scrollToBottom();
    try {
      final r = await ChatService.sendMediaMessage(receiverId: _userId, filePath: path, mediaType: type);
      if (!mounted) return;
      if (r['success']) {
        setState(() {
          final i = _msgs.indexWhere((m) => m['id'] == tempId);
          if (i != -1) {
            _msgs[i]['id'] = r['data']['id'];
            _msgs[i]['created_at'] = r['data']['created_at'];
            _msgs[i]['is_delivered'] = _otherOnline;
            _msgs[i]['media_url'] = r['data']['media_url'];
          }
        });
      } else {
        setState(() => _msgs.removeWhere((m) => m['id'] == tempId));
        showAppSnackBar(context, 'Failed to send media', isError: true);
      }
    } catch (_) {
      setState(() => _msgs.removeWhere((m) => m['id'] == tempId));
      showAppSnackBar(context, 'Failed to send media', isError: true);
    }
  }

  Widget _mediaBtn(IconData icon, String label, Color color, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 52, height: 52, decoration: BoxDecoration(color: color.withOpacity(0.12), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 24)),
      const SizedBox(height: 6),
      Text(label, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey600)),
    ]),
  );

  @override
  void dispose() {
    _sendWs({'type': 'leave_conversation', 'conversation_id': _convId});
    _typingTimer?.cancel();
    _recordingTimer?.cancel();
    _audioRecorder?.closeRecorder();
    _wsSub?.cancel();
    _msgCtrl.removeListener(_onTextChanged);
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: AppColors.primary, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.white, size: 20), onPressed: () => Navigator.of(context).pop()),
        titleSpacing: 0,
        title: Row(children: [
          // Profile pic with online dot
          Stack(children: [
            CircleAvatar(
                radius: 19,
                backgroundColor: Colors.white24,
                child: ClipOval(
                  child: SizedBox(
                    width: 38, height: 38,
                    child: _photoUrl.isNotEmpty
                        ? Image.network(_photoUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Center(child: Text(_name.isNotEmpty ? _name[0].toUpperCase() : 'U', style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.white))))
                        : Center(child: Text(_name.isNotEmpty ? _name[0].toUpperCase() : 'U', style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.white))),
                  ),
                ),
            ),
            if (_otherOnline) Positioned(bottom: 0, right: 0, child: Container(width: 10, height: 10,
                decoration: BoxDecoration(color: const Color(0xFF4CAF50), shape: BoxShape.circle, border: Border.all(color: AppColors.primary, width: 1.5)))),
          ]),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_name, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white)),
            // Typing / recording / online / last seen
            Row(children: [
              if (_otherTyping) ...[
                _TypingDots(),
                const SizedBox(width: 4),
              ] else if (_otherRecording) ...[
                const Icon(Icons.mic_rounded, size: 11, color: Color(0xFF90EE90)),
                const SizedBox(width: 2),
              ],
              Expanded(child: Text(_statusText(),
                  style: TextStyle(fontFamily: 'Inter', fontSize: 11,
                      color: (_otherOnline || _otherTyping || _otherRecording) ? const Color(0xFF90EE90) : Colors.white54),
                  overflow: TextOverflow.ellipsis)),
            ]),
          ])),
        ]),
        actions: [
          Builder(builder: (ctx) => IconButton(icon: const Icon(Icons.call_outlined, color: AppColors.white, size: 22), onPressed: () => _showCallOptions(ctx))),
          Builder(builder: (ctx) => IconButton(icon: const Icon(Icons.more_vert_rounded, color: AppColors.white, size: 22), onPressed: () => _showChatOptions(ctx))),
        ],
      ),
      body: Stack(children: [
        Column(children: [
          if (_isBlocked)
            Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 16), color: AppColors.error.withOpacity(0.1),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.block_rounded, size: 13, color: AppColors.error),
                  const SizedBox(width: 6),
                  const Text('You have blocked this user. ', style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.error)),
                  GestureDetector(onTap: () => setState(() => _isBlocked = false),
                      child: const Text('Unblock', style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary, decoration: TextDecoration.underline))),
                ])),
          if (!_isPremium && _sentToday > 0)
            Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 16),
                color: _sentToday >= _freeLimit ? AppColors.error.withOpacity(0.1) : AppColors.primaryLight,
                child: Row(children: [
                  Icon(_sentToday >= _freeLimit ? Icons.lock_rounded : Icons.chat_bubble_outline_rounded, size: 13,
                      color: _sentToday >= _freeLimit ? AppColors.error : AppColors.primary),
                  const SizedBox(width: 6),
                  Expanded(child: Text(
                      _sentToday >= _freeLimit ? 'Free limit reached. ${_resetText.isNotEmpty ? '$_resetText reset' : 'Upgrade karo'}' : '${_freeLimit - _sentToday} free messages left today',
                      style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: _sentToday >= _freeLimit ? AppColors.error : AppColors.primary, fontWeight: FontWeight.w500))),
                  if (_sentToday >= _freeLimit) GestureDetector(onTap: () => Navigator.of(context).pushNamed(AppRoutes.premium),
                      child: const Text('Go Premium', style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w700, decoration: TextDecoration.underline))),
                ])),
          Expanded(
            child: GestureDetector(
              onTap: () { if (_showMediaBar) setState(() => _showMediaBar = false); },
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                  : _msgs.isEmpty
                  ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(width: 60, height: 60, decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
                    child: const Icon(Icons.chat_bubble_outline_rounded, color: AppColors.primary, size: 28)),
                const SizedBox(height: 12),
                Text('Say Assalamu Alaikum to $_name!',
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500), textAlign: TextAlign.center),
              ]))
                  : ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                itemCount: _msgs.length,
                itemBuilder: (_, i) {
                  final m = _msgs[i];
                  final isMe = m['sender_id'] == _myId;
                  final isDeleted = m['content'] == '__deleted__';
                  // Swipe right to quote reply
                  return Dismissible(
                    key: ValueKey('${m['id']}_$i'),
                    direction: DismissDirection.startToEnd,
                    confirmDismiss: (_) async {
                      setState(() => _quotedMsg = m);
                      return false;
                    },
                    background: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                            padding: const EdgeInsets.only(left: 16),
                            child: Container(width: 32, height: 32,
                                decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.15), shape: BoxShape.circle),
                                child: const Icon(Icons.reply_rounded, color: AppColors.primary, size: 18)))),
                    child: GestureDetector(
                      onLongPress: () => _showDeleteOptions(context, m, i),
                      child: m['media_type'] != null
                          ? _MediaBubble(isMe: isMe, mediaPath: m['media_path'], mediaUrl: m['media_url'], mediaType: m['media_type'],
                          isSeen: m['is_seen'] == true, isDelivered: m['is_delivered'] == true, time: _fmtTime(m['created_at']))
                          : _MsgBubble(
                          content: isDeleted ? '' : (m['content'] ?? m['message'] ?? m['text'] ?? ''),
                          isDeleted: isDeleted, isMe: isMe,
                          isSeen: m['is_seen'] == true, isDelivered: m['is_delivered'] == true,
                          time: _fmtTime(m['created_at']),
                          quoteContent: m['quote_content'], quoteSender: m['quote_sender']),
                    ),
                  );
                },
              ),
            ),
          ),
          // Quote reply bar
          if (_quotedMsg != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: AppColors.white, border: Border(top: BorderSide(color: AppColors.primary.withOpacity(0.3)))),
              child: Row(children: [
                Container(width: 3, height: 36, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 8),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(_quotedMsg!['sender_id'] == _myId ? 'You' : _name,
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary)),
                  Text((_quotedMsg!['content'] ?? '').toString(),
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500), overflow: TextOverflow.ellipsis, maxLines: 1),
                ])),
                GestureDetector(onTap: () => setState(() => _quotedMsg = null),
                    child: const Icon(Icons.close_rounded, size: 16, color: AppColors.grey400)),
              ]),
            ),
          // Media bar above input
          if (_showMediaBar)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(color: AppColors.white,
                  border: const Border(top: BorderSide(color: AppColors.grey200)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, -2))]),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _mediaBtn(Icons.photo_library_rounded, 'Gallery', const Color(0xFF9C27B0), () => _pickImage(ImageSource.gallery)),
                _mediaBtn(Icons.camera_alt_rounded, 'Camera', const Color(0xFFE91E63), () => _pickImage(ImageSource.camera)),
                _mediaBtn(Icons.videocam_rounded, 'Video', const Color(0xFF2196F3), () => _pickVideo()),
              ]),
            ),
          // Input bar
          if (!_isBlocked)
            Container(
              padding: EdgeInsets.fromLTRB(10, 8, 10, 8 + MediaQuery.of(context).padding.bottom),
              decoration: BoxDecoration(color: AppColors.white,
                  border: const Border(top: BorderSide(color: AppColors.grey200)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, -2))]),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                // Hide attach button when recording
                if (!_isRecording) GestureDetector(
                    onTap: _toggleMediaBar,
                    child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 36, height: 36,
                        margin: const EdgeInsets.only(right: 6, bottom: 3),
                        decoration: BoxDecoration(color: _showMediaBar ? AppColors.primary : AppColors.primaryLight, shape: BoxShape.circle),
                        child: Icon(_showMediaBar ? Icons.close_rounded : Icons.attach_file_rounded,
                            color: _showMediaBar ? AppColors.white : AppColors.primary, size: 18))),
                // Hide text field when recording — show recording row instead
                if (_isRecording)
                  Expanded(child: Container(
                      height: 44,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: Colors.red.shade200)),
                      child: Row(children: [
                        const Icon(Icons.mic_rounded, color: Colors.red, size: 16),
                        const SizedBox(width: 8),
                        Text(_fmtRecordDuration(_recordingDuration),
                            style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.red)),
                        const SizedBox(width: 6),
                        Expanded(child: Text('Recording...', style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: Colors.red.shade400))),
                        GestureDetector(
                            onTap: _cancelRecording,
                            child: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20)),
                      ])))
                else
                  Expanded(child: TextField(
                      controller: _msgCtrl,
                      maxLines: 4, minLines: 1,
                      enabled: _canSend,
                      onTap: () { if (_showMediaBar) setState(() => _showMediaBar = false); },
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
                      decoration: InputDecoration(
                          hintText: _canSend ? 'Type a message...' : 'Limit reached',
                          hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 13, color: _canSend ? AppColors.grey400 : AppColors.error.withOpacity(0.6)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.grey200, width: 1.5)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.grey200, width: 1.5)),
                          disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide(color: AppColors.error.withOpacity(0.3), width: 1.5)),
                          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                          filled: true, fillColor: const Color(0xFFF5F5F5)))),
                const SizedBox(width: 6),
                // Recording: green send button | Normal: text→send, empty→mic
                if (_isRecording)
                  GestureDetector(
                      onTap: _stopAndSendRecording,
                      child: Container(
                          width: 48, height: 48,
                          decoration: BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: Colors.green.withOpacity(0.4), blurRadius: 10)]),
                          child: const Icon(Icons.send_rounded, color: Colors.white, size: 22)))
                else
                  ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _msgCtrl,
                      builder: (_, val, __) {
                        if (val.text.trim().isNotEmpty) {
                          return GestureDetector(
                              onTap: _canSend ? _send : _showPremiumSheet,
                              child: Container(width: 42, height: 42,
                                  decoration: BoxDecoration(color: _canSend ? AppColors.primary : AppColors.error, shape: BoxShape.circle),
                                  child: Icon(_canSend ? Icons.send_rounded : Icons.lock_rounded, color: Colors.white, size: 18)));
                        }
                        // Mic — tap to start recording
                        return GestureDetector(
                            onTap: _startRecording,
                            child: Container(
                                width: 42, height: 42,
                                decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                                child: const Icon(Icons.mic_rounded, color: Colors.white, size: 22)));
                      }),
              ]),
            )
          else
            Container(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
                color: AppColors.white,
                child: const Text('You cannot send messages to blocked users',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey500), textAlign: TextAlign.center)),
        ]),
        if (_showScrollBtn)
          Positioned(bottom: 80, right: 14,
              child: GestureDetector(
                  onTap: () => _scrollToBottom(animate: true),
                  child: Container(width: 36, height: 36,
                      decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8)]),
                      child: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 22)))),
      ]),
    );
  }
}

// ─── TYPING DOTS ANIMATION ───────────────────────────────────────────────────
class _TypingDots extends StatefulWidget {
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = _ctrl.value;
        return Row(mainAxisSize: MainAxisSize.min, children: List.generate(3, (i) {
          final opacity = ((t * 3 - i) % 1.0).clamp(0.2, 1.0);
          return Container(
              width: 4, height: 4,
              margin: const EdgeInsets.only(right: 2),
              decoration: BoxDecoration(
                  color: const Color(0xFF90EE90).withOpacity(opacity),
                  shape: BoxShape.circle));
        }));
      },
    );
  }
}

// ─── MESSAGE BUBBLE ──────────────────────────────────────────────────────────
class _MsgBubble extends StatelessWidget {
  final String content, time;
  final bool isMe, isSeen, isDelivered, isDeleted;
  final String? quoteContent, quoteSender;
  const _MsgBubble({required this.content, required this.isMe, required this.isSeen, required this.isDelivered, required this.time, this.isDeleted = false, this.quoteContent, this.quoteSender});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        Container(
          margin: const EdgeInsets.only(bottom: 2),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
              color: isDeleted ? AppColors.grey100 : (isMe ? AppColors.primary : AppColors.white),
              borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isMe ? 16 : 4), bottomRight: Radius.circular(isMe ? 4 : 16)),
              border: (isMe && !isDeleted) ? null : Border.all(color: AppColors.grey200),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4)]),
          child: isDeleted
              ? Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.block_rounded, size: 13, color: AppColors.grey400),
            const SizedBox(width: 4),
            Text(isMe ? 'You deleted this message' : 'This message was deleted',
                style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey400, fontStyle: FontStyle.italic)),
          ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (quoteContent != null && quoteContent!.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                    color: isMe ? Colors.white.withOpacity(0.15) : AppColors.grey100,
                    borderRadius: BorderRadius.circular(6),
                    border: Border(left: BorderSide(color: isMe ? Colors.white54 : AppColors.primary, width: 3))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(quoteSender ?? '', style: TextStyle(fontFamily: 'Inter', fontSize: 10, fontWeight: FontWeight.w700, color: isMe ? Colors.white70 : AppColors.primary)),
                  const SizedBox(height: 2),
                  Text(quoteContent!, style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: isMe ? Colors.white60 : AppColors.grey500), maxLines: 2, overflow: TextOverflow.ellipsis),
                ]),
              ),
            Text(content, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: isMe ? AppColors.white : AppColors.black)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 6, left: 4, right: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(time, style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: AppColors.grey400)),
            if (isMe && !isDeleted) ...[
              const SizedBox(width: 3),
              Icon(isSeen ? Icons.done_all_rounded : isDelivered ? Icons.done_all_rounded : Icons.done_rounded,
                  size: 12, color: isSeen ? const Color(0xFF2196F3) : AppColors.grey400),
            ],
          ]),
        ),
      ]),
    );
  }
}

// ─── MEDIA BUBBLE ────────────────────────────────────────────────────────────
class _MediaBubble extends StatefulWidget {
  final bool isMe, isSeen, isDelivered;
  final String? mediaPath, mediaUrl, mediaType, time;
  const _MediaBubble({required this.isMe, required this.isSeen, required this.isDelivered, this.mediaPath, this.mediaUrl, this.mediaType, this.time});
  @override
  State<_MediaBubble> createState() => _MediaBubbleState();
}

class _MediaBubbleState extends State<_MediaBubble> {
  // Audio player state
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _audioLoaded = false;

  @override
  void initState() {
    super.initState();
    if (widget.mediaType == 'audio') {
      _audioPlayer.onDurationChanged.listen((d) { if (mounted) setState(() => _duration = d); });
      _audioPlayer.onPositionChanged.listen((p) { if (mounted) setState(() => _position = p); });
      _audioPlayer.onPlayerStateChanged.listen((s) { if (mounted) setState(() => _isPlaying = s == PlayerState.playing); });
      _audioPlayer.onPlayerComplete.listen((_) { if (mounted) setState(() { _isPlaying = false; _position = Duration.zero; }); });
      _loadAudio();
    }
  }

  Future<void> _loadAudio() async {
    final url = widget.mediaUrl ?? '';
    final path = widget.mediaPath ?? '';
    try {
      if (path.isNotEmpty && File(path).existsSync()) {
        await _audioPlayer.setSourceDeviceFile(path);
      } else if (url.isNotEmpty) {
        await _audioPlayer.setSourceUrl(url);
      }
      setState(() => _audioLoaded = true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildAudioBubble() {
    final bgColor = widget.isMe ? AppColors.primary.withOpacity(0.85) : Colors.grey.shade200;
    final textColor = widget.isMe ? Colors.white : AppColors.black;
    final sliderActive = widget.isMe ? Colors.white : AppColors.primary;
    final sliderInactive = widget.isMe ? Colors.white38 : AppColors.grey300;
    final totalDur = _duration.inSeconds > 0 ? _duration : const Duration(seconds: 1);
    final progress = _position.inSeconds / totalDur.inSeconds;

    return Container(
      width: 230,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        // Play/pause button
        GestureDetector(
            onTap: () async {
              if (!_audioLoaded) await _loadAudio();
              if (_isPlaying) {
                await _audioPlayer.pause();
              } else {
                await _audioPlayer.resume();
              }
            },
            child: Container(
                width: 38, height: 38,
                decoration: BoxDecoration(
                    color: widget.isMe ? Colors.white.withOpacity(0.2) : AppColors.primary.withOpacity(0.12),
                    shape: BoxShape.circle),
                child: Icon(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: widget.isMe ? Colors.white : AppColors.primary, size: 22))),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Progress bar
          ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  backgroundColor: sliderInactive,
                  valueColor: AlwaysStoppedAnimation<Color>(sliderActive),
                  minHeight: 3)),
          const SizedBox(height: 4),
          // Duration
          Text(
              _isPlaying || _position.inSeconds > 0
                  ? '${_fmt(_position)} / ${_fmt(_duration)}'
                  : _fmt(_duration),
              style: TextStyle(fontFamily: 'Inter', fontSize: 10, color: textColor.withOpacity(0.7))),
        ])),
      ]),
    );
  }

  Widget _buildMedia() {
    // Audio — inline player
    if (widget.mediaType == 'audio') {
      return _buildAudioBubble();
    }
    // Local file (just sent by me)
    if (widget.mediaPath != null && File(widget.mediaPath!).existsSync()) {
      if (widget.mediaType == 'image') {
        return Image.file(File(widget.mediaPath!), width: 200, height: 200, fit: BoxFit.cover);
      }
      return Container(width: 200, height: 120, color: Colors.black54,
          child: const Center(child: Icon(Icons.play_circle_filled_rounded, color: Colors.white, size: 48)));
    }
    // Network URL from Cloudinary (received or after upload)
    if (widget.mediaUrl != null && widget.mediaUrl!.isNotEmpty) {
      if (widget.mediaType == 'image') {
        return Image.network(
            widget.mediaUrl!, width: 200, height: 200, fit: BoxFit.cover,
            loadingBuilder: (_, child, progress) => progress == null ? child
                : Container(width: 200, height: 200, color: Colors.black12,
                child: const Center(child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2))),
            errorBuilder: (_, __, ___) => Container(width: 200, height: 200, color: Colors.black12,
                child: const Icon(Icons.broken_image_rounded, color: Colors.white54, size: 40)));
      }
      // Video
      return Container(width: 200, height: 120, color: Colors.black54,
          child: const Center(child: Icon(Icons.play_circle_filled_rounded, color: Colors.white, size: 48)));
    }
    // Fallback placeholder
    return Container(width: 200, height: 120, color: Colors.black12,
        child: Center(child: Icon(
            widget.mediaType == 'image' ? Icons.image_rounded : Icons.videocam_rounded,
            color: AppColors.grey300, size: 40)));
  }

  void _openMedia(BuildContext context) {
    if (widget.mediaType == 'image') {
      Navigator.push(context, MaterialPageRoute(
          builder: (_) => _ImageViewerScreen(mediaUrl: widget.mediaUrl ?? '', mediaPath: widget.mediaPath ?? '')));
    } else if (widget.mediaType == 'video') {
      final url = widget.mediaUrl ?? '';
      if (url.isNotEmpty) Navigator.push(context, MaterialPageRoute(builder: (_) => _VideoViewerScreen(videoUrl: url)));
    }
    // Audio — no separate screen, inline player handles it
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: widget.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(crossAxisAlignment: widget.isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        GestureDetector(
          onTap: () => _openMedia(context),
          child: widget.mediaType == 'audio'
              ? _buildMedia()  // Audio — no rounded clip, plain bubble
              : ClipRRect(
              borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(widget.isMe ? 16 : 4), bottomRight: Radius.circular(widget.isMe ? 4 : 16)),
              child: Container(
                  margin: const EdgeInsets.only(bottom: 2),
                  color: widget.isMe ? AppColors.primary : Colors.black12,
                  child: _buildMedia())),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 6, left: 4, right: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.time ?? '', style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: AppColors.grey400)),
            if (widget.isMe) ...[
              const SizedBox(width: 3),
              Icon(widget.isSeen ? Icons.done_all_rounded : widget.isDelivered ? Icons.done_all_rounded : Icons.done_rounded,
                  size: 12, color: widget.isSeen ? const Color(0xFF2196F3) : AppColors.grey400),
            ],
          ]),
        ),
      ]),
    );
  }
}

// ─── IMAGE VIEWER ─────────────────────────────────────────────────────────────
class _ImageViewerScreen extends StatelessWidget {
  final String mediaUrl, mediaPath;
  const _ImageViewerScreen({required this.mediaUrl, required this.mediaPath});
  @override
  Widget build(BuildContext context) {
    ImageProvider img;
    if (mediaPath.isNotEmpty && File(mediaPath).existsSync()) {
      img = FileImage(File(mediaPath));
    } else if (mediaUrl.isNotEmpty) {
      img = NetworkImage(mediaUrl);
    } else {
      return const Scaffold(backgroundColor: Colors.black,
          body: Center(child: Icon(Icons.broken_image_rounded, color: Colors.white54, size: 60)));
    }
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black,
          iconTheme: const IconThemeData(color: Colors.white), elevation: 0),
      body: PhotoView(imageProvider: img,
          minScale: PhotoViewComputedScale.contained,
          maxScale: PhotoViewComputedScale.covered * 3,
          backgroundDecoration: const BoxDecoration(color: Colors.black)),
    );
  }
}

// ─── VIDEO VIEWER ─────────────────────────────────────────────────────────────
class _VideoViewerScreen extends StatefulWidget {
  final String videoUrl;
  const _VideoViewerScreen({required this.videoUrl});
  @override
  State<_VideoViewerScreen> createState() => _VideoViewerScreenState();
}

class _VideoViewerScreenState extends State<_VideoViewerScreen> {
  late VideoPlayerController _ctrl;
  bool _initialized = false;
  @override
  void initState() {
    super.initState();
    _ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        if (mounted) { setState(() => _initialized = true); _ctrl.play(); }
      });
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white), elevation: 0),
      body: Center(
        child: _initialized
            ? AspectRatio(
            aspectRatio: _ctrl.value.aspectRatio,
            child: Stack(alignment: Alignment.bottomCenter, children: [
              VideoPlayer(_ctrl),
              VideoProgressIndicator(_ctrl, allowScrubbing: true,
                  colors: const VideoProgressColors(playedColor: AppColors.primary)),
              Positioned(bottom: 24,
                  child: GestureDetector(
                      onTap: () => setState(() => _ctrl.value.isPlaying ? _ctrl.pause() : _ctrl.play()),
                      child: Container(width: 52, height: 52,
                          decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                          child: Icon(_ctrl.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              color: Colors.white, size: 30)))),
            ]))
            : const CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }
}

// ─── AUDIO PLAYER SCREEN ──────────────────────────────────────────────────────
class _AudioPlayerScreen extends StatefulWidget {
  final String audioUrl;
  const _AudioPlayerScreen({required this.audioUrl});
  @override
  State<_AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<_AudioPlayerScreen> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  @override
  void initState() {
    super.initState();
    _player.onDurationChanged.listen((d) { if (mounted) setState(() => _duration = d); });
    _player.onPositionChanged.listen((p) { if (mounted) setState(() => _position = p); });
    _player.onPlayerStateChanged.listen((s) { if (mounted) setState(() => _isPlaying = s == PlayerState.playing); });
    _player.setSourceUrl(widget.audioUrl);
    // Auto-play after source is set
    _player.resume();
  }
  @override
  void dispose() { _player.dispose(); super.dispose(); }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
          backgroundColor: AppColors.primary,
          iconTheme: const IconThemeData(color: Colors.white),
          title: const Text('Voice Message', style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white))),
      body: Center(child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 90, height: 90,
              decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
              child: const Icon(Icons.mic_rounded, color: AppColors.primary, size: 44)),
          const SizedBox(height: 28),
          Slider(
              value: _position.inSeconds.toDouble(),
              max: _duration.inSeconds > 0 ? _duration.inSeconds.toDouble() : 1,
              activeColor: AppColors.primary, inactiveColor: AppColors.grey200,
              onChanged: (v) => _player.seek(Duration(seconds: v.toInt()))),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(_fmt(_position), style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey500)),
                Text(_fmt(_duration), style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey500)),
              ])),
          const SizedBox(height: 24),
          GestureDetector(
              onTap: () => _isPlaying ? _player.pause() : _player.resume(),
              child: Container(width: 64, height: 64,
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: Colors.white, size: 34))),
        ]),
      )),
    );
  }
}

// ─── BLOCKED USERS SCREEN ────────────────────────────────────────────────────
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});
  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  List<Map<String, dynamic>> _blocked = [];
  bool _isLoading = true;
  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final r = await ApiClient.get(ApiConstants.blockedUsers);
      if (mounted) setState(() { _blocked = List<Map<String, dynamic>>.from(r.data ?? []); _isLoading = false; });
    } catch (_) { if (mounted) setState(() => _isLoading = false); }
  }

  Future<void> _unblock(String uid) async {
    try {
      await ApiClient.post('${ApiConstants.blockUser}/$uid');
      setState(() => _blocked.removeWhere((u) => u['user_id'] == uid));
      showAppSnackBar(context, 'User unblocked');
    } catch (_) { showAppSnackBar(context, 'Failed to unblock', isError: true); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: const CustomAppBar(title: 'Blocked Users'),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _blocked.isEmpty
          ? const EmptyState(icon: Icons.block_rounded, title: 'No Blocked Users', subtitle: 'You have not blocked anyone')
          : ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: _blocked.length,
          itemBuilder: (_, i) {
            final u = _blocked[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.grey200),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)]),
              child: Row(children: [
                CircleAvatar(radius: 22, backgroundColor: AppColors.grey200,
                    child: Text((u['full_name'] ?? 'U')[0].toUpperCase(), style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.grey600))),
                const SizedBox(width: 12),
                Expanded(child: Text(u['full_name'] ?? 'User', style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.black))),
                SizedBox(height: 32, child: OutlinedButton(
                    onPressed: () => _unblock(u['user_id'] ?? ''),
                    style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.primary, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), padding: const EdgeInsets.symmetric(horizontal: 12)),
                    child: const Text('Unblock', style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)))),
              ]),
            );
          }),
    );
  }
}

// ─── HELP & SUPPORT SCREEN ───────────────────────────────────────────────────
class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = [
      {'icon': Icons.chat_bubble_outline_rounded, 'title': 'How to send a message?', 'subtitle': 'Open any profile and tap Message to start chatting.'},
      {'icon': Icons.workspace_premium_rounded, 'title': 'What is Premium?', 'subtitle': 'Premium gives you unlimited messages, profile boosts, and more.'},
      {'icon': Icons.block_rounded, 'title': 'How to block a user?', 'subtitle': 'Open a chat, tap the 3-dot menu, and select Block User.'},
      {'icon': Icons.privacy_tip_outlined, 'title': 'Is my data safe?', 'subtitle': 'Yes. We never share your personal information with third parties.'},
      {'icon': Icons.phone_outlined, 'title': 'Contact Support', 'subtitle': 'Email us at support@robina.app for any queries.'},
    ];

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: const CustomAppBar(title: 'Help & Support'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              Container(width: 44, height: 44, decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.15), shape: BoxShape.circle),
                  child: const Icon(Icons.support_agent_rounded, color: AppColors.primary, size: 24)),
              const SizedBox(width: 12),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Robina Support', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.black)),
                Text('We usually reply within 24 hours', style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey500)),
              ])),
            ]),
          ),
          const SizedBox(height: 20),
          const Text('Frequently Asked Questions', style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.black)),
          const SizedBox(height: 12),
          ...items.map((item) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.grey200),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 6)],
            ),
            child: ListTile(
              leading: Container(width: 36, height: 36, decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
                  child: Icon(item['icon'] as IconData, color: AppColors.primary, size: 18)),
              title: Text(item['title'] as String, style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.black)),
              subtitle: Text(item['subtitle'] as String, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            ),
          )).toList(),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, height: 46,
              child: ElevatedButton.icon(
                  onPressed: () => showAppSnackBar(context, 'Email: support@robina.app'),
                  icon: const Icon(Icons.email_outlined, color: AppColors.white, size: 18),
                  label: const Text('Contact Us', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white)),
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
        ],
      ),
    );
  }
}