import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/chat_service.dart';
import '../../services/storage_service.dart';
import '../../utils/api_constants.dart';
import '../../services/api_client.dart';
import '../calls/call_screens.dart';

// ─── INBOX SCREEN ─────────────────────────────────────────────
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _search = '';

  List<Map<String, dynamic>> _conversations = [];
  bool _isLoading = true;
  bool _hasError = false;

  bool _hasUnreadMissedCalls = false;

  WebSocketChannel? _wsChannel;
  StreamSubscription? _wsSub;
  bool _wsConnected = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == 2 && _hasUnreadMissedCalls) {
        setState(() => _hasUnreadMissedCalls = false);
      }
      if (_tabController.index == 0) {
        _loadConversations();
      }
    });
    _loadConversations();
    _checkMissedCalls();
    _connectWebSocket();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _wsSub?.cancel();
    _wsChannel?.sink.close();
    super.dispose();
  }

  Future<void> _connectWebSocket() async {
    try {
      final wsUrl = await ChatService.getWsUrl();
      _wsChannel = WebSocketChannel.connect(Uri.parse(wsUrl));
      _wsSub = _wsChannel!.stream.listen(
            (data) {
          if (!mounted) return;
          try {
            final msg = jsonDecode(data);
            final type = msg['type'];
            if (type == 'connected') {
              setState(() => _wsConnected = true);
            } else if (type == 'incoming_call') {
              _handleIncomingCall(msg);
            } else if (type == 'new_message') {
              _loadConversations();
            }
          } catch (_) {}
        },
        onError: (_) {
          if (mounted) setState(() => _wsConnected = false);
          Future.delayed(const Duration(seconds: 5), () {
            if (mounted) _connectWebSocket();
          });
        },
        onDone: () {
          if (mounted) setState(() => _wsConnected = false);
          Future.delayed(const Duration(seconds: 5), () {
            if (mounted) _connectWebSocket();
          });
        },
      );
    } catch (_) {
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted) _connectWebSocket();
      });
    }
  }

  void _handleIncomingCall(Map<String, dynamic> msg) {
    final callerName = msg['caller_name'] ?? 'Unknown';
    final channelName = msg['channel_name'] ?? '';
    final callType = msg['call_type'] ?? 'audio';

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _IncomingCallSheet(
        callerName: callerName,
        channelName: channelName,
        callType: callType,
        onAccept: () {
          Navigator.pop(context);
          if (callType == 'video') {
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => VideoCallScreen(calleeName: callerName, channelName: channelName),
            ));
          } else {
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => AudioCallScreen(calleeName: callerName, channelName: channelName),
            ));
          }
        },
        onDecline: () => Navigator.pop(context),
      ),
    );
  }

  Future<void> _checkMissedCalls() async {
    try {
      final response = await ApiClient.get('/calls/history');
      if (mounted) {
        final calls = List.from(response.data ?? []);
        final hasUnread = calls.any((c) =>
        c['status'] == 'missed' &&
            c['is_outgoing'] == false &&
            (c['is_seen'] == false || c['is_seen'] == null));
        setState(() => _hasUnreadMissedCalls = hasUnread);
      }
    } catch (_) {}
  }

  Future<void> _loadConversations() async {
    setState(() { _isLoading = true; _hasError = false; });
    final result = await ChatService.getConversations();
    if (!mounted) return;
    if (result['success']) {
      setState(() {
        _conversations = List<Map<String, dynamic>>.from(result['data'] ?? []);
        _isLoading = false;
      });
    } else {
      setState(() { _isLoading = false; _hasError = true; });
    }
  }

  List<Map<String, dynamic>> get _filtered => _conversations
      .where((c) => (c['other_user_name'] ?? '')
      .toString().toLowerCase().contains(_search.toLowerCase()))
      .toList();

  List<Map<String, dynamic>> get _unread =>
      _filtered.where((c) => (c['unread_count'] ?? 0) > 0).toList();

  int get _unreadCount =>
      _conversations.where((c) => (c['unread_count'] ?? 0) > 0).length;

  Future<void> _deleteConversation(String convId) async {
    final result = await ChatService.deleteConversation(convId);
    if (result['success'] && mounted) {
      setState(() => _conversations.removeWhere((c) => c['id'] == convId));
      showAppSnackBar(context, 'Conversation deleted');
    } else {
      showAppSnackBar(context, 'Failed to delete conversation', isError: true);
    }
  }

  void _openChat(Map<String, dynamic> conv) {
    setState(() {
      final idx = _conversations.indexWhere((x) => x['id'] == conv['id']);
      if (idx != -1) _conversations[idx]['unread_count'] = 0;
    });
    Navigator.of(context).pushNamed(
      AppRoutes.chat,
      arguments: {
        'name': conv['other_user_name'] ?? 'User',
        'userId': conv['other_user_id'] ?? '',
        'conversationId': conv['id'] ?? '',
      },
    ).then((_) => _loadConversations());
  }

  void _showThreeDot() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4,
              margin: const EdgeInsets.only(top: 8, bottom: 12),
              decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2)),
            ),
            _BottomSheetTile(icon: Icons.block_rounded, label: 'Blocked Users',
                onTap: () { Navigator.pop(context); Navigator.of(context).pushNamed(AppRoutes.blockedUsers); }),
            _BottomSheetTile(icon: Icons.help_outline_rounded, label: 'Help & Support',
                onTap: () { Navigator.pop(context); Navigator.of(context).pushNamed(AppRoutes.helpSupport); }),
            _BottomSheetTile(icon: Icons.settings_outlined, label: 'Settings',
                onTap: () { Navigator.pop(context); Navigator.of(context).pushNamed(AppRoutes.settings); }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        automaticallyImplyLeading: false,
        elevation: 0,
        title: Row(
          children: [
            const Text('Inbox', style: TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.white)),
            if (_unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
                child: Text('$_unreadCount', style: const TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.white)),
              ),
            ],
            const SizedBox(width: 8),
            Container(width: 7, height: 7,
              decoration: BoxDecoration(
                color: _wsConnected ? const Color(0xFF4CAF50) : AppColors.grey400,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded, color: AppColors.white, size: 22), onPressed: _loadConversations),
          IconButton(icon: const Icon(Icons.more_vert_rounded, color: AppColors.white, size: 22), onPressed: _showThreeDot),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: SizedBox(
              height: 42,
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _search = v),
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
                decoration: InputDecoration(
                  hintText: 'Search conversations...',
                  hintStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey400),
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.grey500, size: 18),
                  suffixIcon: _search.isNotEmpty
                      ? GestureDetector(
                      onTap: () { _searchController.clear(); setState(() => _search = ''); },
                      child: const Icon(Icons.close_rounded, color: AppColors.grey400, size: 16))
                      : null,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.grey200, width: 1.5)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                  filled: true, fillColor: AppColors.grey100,
                ),
              ),
            ),
          ),
          Container(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.grey200))),
            child: TabBar(
              controller: _tabController,
              indicatorColor: AppColors.primary,
              indicatorWeight: 2.5,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.grey500,
              labelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600),
              unselectedLabelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13),
              tabs: [
                const Tab(text: 'All Chats'),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Unread'),
                      if (_unreadCount > 0) ...[
                        const SizedBox(width: 4),
                        Container(
                          width: 16, height: 16,
                          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                          child: Center(child: Text('$_unreadCount', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.white))),
                        ),
                      ],
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Calls'),
                      if (_hasUnreadMissedCalls) ...[
                        const SizedBox(width: 4),
                        Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : _hasError
                ? Center(child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.wifi_off_rounded, size: 44, color: AppColors.grey300),
                const SizedBox(height: 12),
                const Text('Could not load inbox', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500)),
                const SizedBox(height: 12),
                TextButton(onPressed: _loadConversations, child: const Text('Retry', style: TextStyle(color: AppColors.primary))),
              ],
            ))
                : TabBarView(
              controller: _tabController,
              children: [
                _buildChatList(_filtered),
                _buildChatList(_unread),
                _CallsHistoryTab(onAllSeen: () => setState(() => _hasUnreadMissedCalls = false)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatList(List<Map<String, dynamic>> convs) {
    if (convs.isEmpty) {
      return const EmptyState(icon: Icons.chat_bubble_outline_rounded, title: 'No Conversations', subtitle: 'Start a conversation to see it here');
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadConversations,
      child: ListView.builder(
        itemCount: convs.length,
        itemBuilder: (_, i) {
          final c = convs[i];
          return _ChatTile(conversation: c, onTap: () => _openChat(c), onDelete: () => _deleteConversation(c['id'] ?? ''));
        },
      ),
    );
  }
}

// ── INCOMING CALL SHEET ───────────────────────────────────────
class _IncomingCallSheet extends StatefulWidget {
  final String callerName, channelName, callType;
  final VoidCallback onAccept, onDecline;
  const _IncomingCallSheet({required this.callerName, required this.channelName, required this.callType, required this.onAccept, required this.onDecline});
  @override
  State<_IncomingCallSheet> createState() => _IncomingCallSheetState();
}

class _IncomingCallSheetState extends State<_IncomingCallSheet> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat(reverse: true);
    _anim = Tween<double>(begin: 1.0, end: 1.1).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: Color(0xFF0D2E1A), borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(context).padding.bottom + 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
          const Icon(Icons.call_received_rounded, color: Colors.white38, size: 20),
          const SizedBox(height: 6),
          Text(widget.callType == 'video' ? 'Incoming Video Call' : 'Incoming Audio Call',
              style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: Colors.white60)),
          const SizedBox(height: 20),
          AnimatedBuilder(
            animation: _anim,
            builder: (_, child) => Transform.scale(scale: _anim.value, child: child),
            child: Container(
              width: 90, height: 90,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white24, width: 3), color: AppColors.primary.withOpacity(0.3)),
              child: Center(child: Text(widget.callerName.isNotEmpty ? widget.callerName[0].toUpperCase() : '?',
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 36, fontWeight: FontWeight.w700, color: Colors.white))),
            ),
          ),
          const SizedBox(height: 16),
          Text(widget.callerName, style: const TextStyle(fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Column(children: [
                GestureDetector(onTap: widget.onDecline,
                    child: Container(width: 68, height: 68, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                        child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 30))),
                const SizedBox(height: 8),
                const Text('Decline', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: Colors.white70)),
              ]),
              Column(children: [
                GestureDetector(onTap: widget.onAccept,
                    child: Container(width: 68, height: 68,
                        decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: AppColors.success.withOpacity(0.5), blurRadius: 16)]),
                        child: Icon(widget.callType == 'video' ? Icons.videocam_rounded : Icons.call_rounded, color: Colors.white, size: 30))),
                const SizedBox(height: 8),
                const Text('Accept', style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: Colors.white70)),
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

// ── CALLS HISTORY TAB ─────────────────────────────────────────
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
  void initState() { super.initState(); _loadHistory(); }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);
    try {
      final response = await ApiClient.get('/calls/history');
      if (mounted) {
        setState(() {
          _calls = List<Map<String, dynamic>>.from(response.data ?? []);
          _isLoading = false;
        });
      }
    } catch (_) { if (mounted) setState(() => _isLoading = false); }
  }

  String _formatTime(String? timeStr) {
    if (timeStr == null) return '';
    try {
      DateTime dt = DateTime.parse(timeStr);
      if (!timeStr.contains('Z') && !timeStr.contains('+')) {
        dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second, dt.millisecond);
      }
      dt = dt.toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inHours < 1) return '${diff.inMinutes}m ago';
      if (diff.inDays < 1) {
        final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
        final ampm = dt.hour < 12 ? 'AM' : 'PM';
        return '${hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
      }
      if (diff.inDays == 1) return 'Yesterday';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return ''; }
  }

  String _formatDuration(String? seconds) {
    if (seconds == null || seconds == '0') return '';
    final s = int.tryParse(seconds) ?? 0;
    if (s == 0) return '';
    final m = s ~/ 60; final rem = s % 60;
    return m == 0 ? '${s}s' : '${m}m ${rem}s';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    if (_calls.isEmpty) return const EmptyState(icon: Icons.call_outlined, title: 'No Call History', subtitle: 'Your call history will appear here');

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadHistory,
      child: ListView.builder(
        itemCount: _calls.length,
        itemBuilder: (_, i) {
          final call = _calls[i];
          final isOutgoing = call['is_outgoing'] == true;
          final status = call['status'] ?? 'missed';
          final callType = call['call_type'] ?? 'audio';
          final name = call['other_user_name'] ?? 'User';
          final userId = call['other_user_id'] ?? '';
          final photo = call['other_user_photo'];
          final time = _formatTime(call['created_at']);
          final duration = _formatDuration(call['duration_seconds']);
          final isMissed = status == 'missed' && !isOutgoing;
          final isUnread = isMissed && (call['is_seen'] == false || call['is_seen'] == null);

          Color statusColor = isMissed ? AppColors.error : isOutgoing ? AppColors.primary : AppColors.success;
          IconData directionIcon = isMissed ? Icons.call_missed_rounded : isOutgoing ? Icons.call_made_rounded : Icons.call_received_rounded;

          return GestureDetector(
            onTap: () {
              if (isUnread) {
                setState(() => _calls[i]['is_seen'] = true);
                final stillUnread = _calls.any((c) =>
                c['status'] == 'missed' && c['is_outgoing'] == false &&
                    (c['is_seen'] == false || c['is_seen'] == null));
                if (!stillUnread) widget.onAllSeen?.call();
              }
            },
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              tileColor: isUnread ? AppColors.error.withOpacity(0.04) : null,
              leading: Stack(children: [
                CircleAvatar(radius: 24, backgroundColor: AppColors.primaryLight,
                    backgroundImage: photo != null ? NetworkImage(photo) : null,
                    child: photo == null ? Text(name[0].toUpperCase(), style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary)) : null),
                Positioned(bottom: 0, right: 0, child: Container(width: 18, height: 18,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle, border: Border.all(color: AppColors.white, width: 1.5)),
                    child: Icon(callType == 'video' ? Icons.videocam_rounded : Icons.call_rounded, size: 9, color: Colors.white))),
              ]),
              title: Row(children: [
                Expanded(child: Text(name, style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: isMissed ? AppColors.error : AppColors.black))),
                if (isUnread) Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle)),
              ]),
              subtitle: Row(children: [
                Icon(directionIcon, size: 13, color: statusColor),
                const SizedBox(width: 4),
                Text(
                    isMissed ? 'Missed ${callType == 'video' ? 'Video' : 'Audio'} Call'
                        : isOutgoing ? 'Outgoing ${callType == 'video' ? 'Video' : 'Audio'} Call'
                        : 'Incoming ${callType == 'video' ? 'Video' : 'Audio'} Call',
                    style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: isMissed ? AppColors.error : AppColors.grey500)),
                if (duration.isNotEmpty) ...[
                  const Text(' · ', style: TextStyle(color: AppColors.grey400)),
                  Text(duration, style: const TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.grey500)),
                ],
              ]),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(time, style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: isUnread ? AppColors.error : AppColors.grey400, fontWeight: isUnread ? FontWeight.w600 : FontWeight.w400)),
                  const SizedBox(height: 4),
                  GestureDetector(
                      onTap: () => Navigator.of(context).pushNamed(
                          callType == 'video' ? AppRoutes.videoCall : AppRoutes.audioCall,
                          arguments: {'name': name, 'userId': userId}),
                      child: Container(padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
                          child: Icon(callType == 'video' ? Icons.videocam_rounded : Icons.call_rounded, size: 14, color: AppColors.primary))),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── CHAT TILE ─────────────────────────────────────────────────
class _ChatTile extends StatefulWidget {
  final Map<String, dynamic> conversation;
  final VoidCallback onTap, onDelete;
  const _ChatTile({required this.conversation, required this.onTap, required this.onDelete});
  @override
  State<_ChatTile> createState() => _ChatTileState();
}

class _ChatTileState extends State<_ChatTile> {
  bool _pressing = false;

  void _onLongPressStart(_) {
    setState(() => _pressing = true);
    Future.delayed(const Duration(milliseconds: 500), () {
      if (_pressing && mounted) { setState(() => _pressing = false); _showDeleteSheet(); }
    });
  }

  void _onLongPressEnd(_) => setState(() => _pressing = false);

  void _showDeleteSheet() {
    final c = widget.conversation;
    showModalBottomSheet(
      context: context, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 12),
              decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(children: [
              CircleAvatar(radius: 20, backgroundColor: AppColors.primaryLight,
                  child: Text((c['other_user_name'] ?? 'U')[0].toUpperCase(),
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary))),
              const SizedBox(width: 10),
              Text(c['other_user_name'] ?? 'User',
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.black)),
            ]),
          ),
          const Divider(color: AppColors.grey200),
          _BottomSheetTile(icon: Icons.delete_outline_rounded, label: 'Delete Conversation', color: AppColors.error,
              onTap: () { Navigator.pop(context); widget.onDelete(); }),
          _BottomSheetTile(icon: Icons.block_rounded, label: 'Block User', color: AppColors.error,
              onTap: () { Navigator.pop(context); showAppSnackBar(context, '${c['other_user_name']} blocked'); }),
          _BottomSheetTile(icon: Icons.notifications_off_outlined, label: 'Mute Notifications',
              onTap: () { Navigator.pop(context); showAppSnackBar(context, '${c['other_user_name']} muted'); }),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  String _formatTime(String? timeStr) {
    if (timeStr == null) return '';
    try {
      DateTime dt = DateTime.parse(timeStr);
      if (!timeStr.contains('Z') && !timeStr.contains('+')) {
        dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second, dt.millisecond);
      }
      dt = dt.toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inSeconds < 60) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) {
        final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
        final ampm = dt.hour < 12 ? 'AM' : 'PM';
        return '${hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
      }
      if (diff.inDays == 1) return 'Yesterday';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return ''; }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.conversation;
    final name = c['other_user_name'] ?? 'User';
    final lastMsg = c['last_message'] ?? c['last_message_text'] ?? c['last_message_content'] ?? c['message'] ?? '';
    final unread = c['unread_count'] ?? 0;
    final photoUrl = c['other_user_photo'];
    final isOnline = c['is_online'] ?? false;
    final time = _formatTime(c['last_message_time'] ?? c['updated_at'] ?? c['last_activity'] ?? c['created_at']);
    final hasUnread = unread > 0;

    return GestureDetector(
      onTap: widget.onTap,
      onLongPressStart: _onLongPressStart,
      onLongPressEnd: _onLongPressEnd,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        color: _pressing ? AppColors.primaryLight : AppColors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          Stack(children: [
            CircleAvatar(radius: 24, backgroundColor: AppColors.primaryLight,
                backgroundImage: photoUrl != null && photoUrl != '' ? NetworkImage(photoUrl) : null,
                child: photoUrl == null || photoUrl == '' ? Text(name[0].toUpperCase(),
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary)) : null),
            // ✅ Sirf ek green dot — online ho tab
            if (isOnline) Positioned(bottom: 1, right: 1, child: Container(width: 10, height: 10,
                decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle, border: Border.all(color: AppColors.white, width: 1.5)))),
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
            // ✅ Sirf last message — last seen NAHI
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

// ── BOTTOM SHEET TILE ─────────────────────────────────────────
class _BottomSheetTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  const _BottomSheetTile({required this.icon, required this.label, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Icon(icon, color: color ?? AppColors.primary, size: 20),
      title: Text(label, style: TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500, color: color ?? AppColors.black)),
      onTap: onTap,
    );
  }
}

// ─── CHAT SCREEN ──────────────────────────────────────────────
class ChatScreen extends StatefulWidget {
  final String name, userId, conversationId;
  final bool isBlocked;
  const ChatScreen({super.key, this.name = 'User', this.userId = '', this.conversationId = '', this.isBlocked = false});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true, _isBlocked = false, _isSending = false;
  String? _myUserId;
  String _conversationId = '';

  static const int _freeMessageLimit = 5;
  int _messagesSentToday = 0;
  bool _isPremium = false;
  DateTime? _limitResetTime;

  WebSocketChannel? _channel;
  StreamSubscription? _wsSub;
  bool _wsConnected = false;

  @override
  void initState() {
    super.initState();
    _isBlocked = widget.isBlocked;
    _conversationId = widget.conversationId;
    _init();
  }

  Future<void> _init() async {
    _myUserId = await StorageService.getUserId();
    if (_conversationId.isEmpty && widget.userId.isNotEmpty) {
      final convId = await _findOrNullConversationId(widget.userId);
      if (convId != null) setState(() => _conversationId = convId);
    }
    await _loadMessages();
    await _connectWebSocket();
    _checkPremium();
  }

  Future<String?> _findOrNullConversationId(String userId) async {
    try {
      final result = await ChatService.getConversations();
      if (result['success']) {
        final list = List<Map<String, dynamic>>.from(result['data'] ?? []);
        final found = list.firstWhere((c) => c['other_user_id'] == userId, orElse: () => {});
        if (found.isNotEmpty) return found['id'];
      }
    } catch (_) {}
    return null;
  }

  Future<void> _checkPremium() async {
    try {
      final response = await ApiClient.get(ApiConstants.mySubscription);
      if (mounted) setState(() => _isPremium = response.data['is_premium'] ?? false);
    } catch (_) {}
  }

  Future<void> _loadMessages() async {
    if (_conversationId.isEmpty) { setState(() => _isLoading = false); return; }
    final result = await ChatService.getMessages(_conversationId);
    if (!mounted) return;
    if (result['success']) {
      final msgs = List<Map<String, dynamic>>.from(result['data'] ?? []);
      setState(() {
        _messages = msgs;
        final today = DateTime.now();
        final todayMsgs = msgs.where((m) {
          if (m['sender_id'] != _myUserId) return false;
          try {
            DateTime dt = DateTime.parse(m['created_at'] ?? '');
            if (!m['created_at'].toString().contains('Z') && !m['created_at'].toString().contains('+')) {
              dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second).toLocal();
            } else { dt = dt.toLocal(); }
            return dt.year == today.year && dt.month == today.month && dt.day == today.day;
          } catch (_) { return false; }
        }).toList();
        _messagesSentToday = todayMsgs.length;
        if (todayMsgs.isNotEmpty) {
          try {
            DateTime lastMsgTime = DateTime.parse(todayMsgs.last['created_at'] ?? '');
            if (!todayMsgs.last['created_at'].toString().contains('Z') && !todayMsgs.last['created_at'].toString().contains('+')) {
              lastMsgTime = DateTime.utc(lastMsgTime.year, lastMsgTime.month, lastMsgTime.day, lastMsgTime.hour, lastMsgTime.minute).toLocal();
            } else { lastMsgTime = lastMsgTime.toLocal(); }
            _limitResetTime = lastMsgTime.add(const Duration(hours: 24));
          } catch (_) {}
        }
        _isLoading = false;
      });
      _scrollToBottom();
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _connectWebSocket() async {
    try {
      final wsUrl = await ChatService.getWsUrl();
      _channel = WebSocketChannel.connect(Uri.parse(wsUrl));
      _wsSub = _channel!.stream.listen(
            (data) {
          if (!mounted) return;
          final msg = jsonDecode(data);
          final type = msg['type'];
          if (type == 'connected') {
            setState(() => _wsConnected = true);
          } else if (type == 'new_message') {
            final senderId = msg['sender_id'] ?? '';
            final msgConvId = msg['conversation_id'] ?? '';
            final relevant = _conversationId.isNotEmpty
                ? msgConvId == _conversationId
                : (senderId == widget.userId || senderId == _myUserId);
            if (relevant) {
              if (_conversationId.isEmpty && msgConvId.isNotEmpty) {
                setState(() => _conversationId = msgConvId);
              }
              final content = msg['content'] ?? msg['message'] ?? msg['text'] ?? '';
              setState(() {
                _messages.add({'id': msg['id'], 'sender_id': senderId, 'content': content, 'is_seen': false, 'created_at': msg['created_at']});
                if (senderId == _myUserId) _messagesSentToday++;
              });
              _scrollToBottom();
              if (senderId != _myUserId && msg['id'] != null) {
                _sendWsMessage({'type': 'seen', 'message_id': msg['id']});
              }
            }
          } else if (type == 'message_seen') {
            final msgId = msg['message_id'];
            setState(() {
              final idx = _messages.indexWhere((m) => m['id'] == msgId);
              if (idx != -1) _messages[idx]['is_seen'] = true;
            });
          }
        },
        onError: (_) { if (mounted) setState(() => _wsConnected = false); },
        onDone: () { if (mounted) setState(() => _wsConnected = false); },
      );
    } catch (_) {}
  }

  void _sendWsMessage(Map<String, dynamic> data) {
    try { _channel?.sink.add(jsonEncode(data)); } catch (_) {}
  }

  bool get _canSendMessage {
    if (_isPremium) return true;
    if (_messagesSentToday < _freeMessageLimit) return true;
    if (_limitResetTime != null && DateTime.now().isAfter(_limitResetTime!)) {
      _messagesSentToday = 0; _limitResetTime = null; return true;
    }
    return false;
  }

  String get _remainingTimeText {
    if (_limitResetTime == null) return '';
    final diff = _limitResetTime!.difference(DateTime.now());
    if (diff.isNegative) return '';
    final h = diff.inHours; final m = diff.inMinutes % 60;
    return h > 0 ? '${h}h ${m}m mein' : '${m}m mein';
  }

  void _showPremiumPopup() {
    showModalBottomSheet(
      context: context, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).padding.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
          Container(width: 60, height: 60,
              decoration: BoxDecoration(color: const Color(0xFFD4AF37).withOpacity(0.15), shape: BoxShape.circle),
              child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFD4AF37), size: 30)),
          const SizedBox(height: 14),
          const Text('Message Limit Reached', style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.black)),
          const SizedBox(height: 8),
          Text(
              _remainingTimeText.isNotEmpty
                  ? 'Aapne aaj ke 5 free messages use kar liye. $_remainingTimeText 5 aur messages milenge. Premium pe unlimited messaging!'
                  : 'Aapne aaj ke 5 free messages use kar liye. Premium pe unlimited messaging!',
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey600, height: 1.5)),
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

  Future<void> _sendMessage() async {
    final content = _msgController.text.trim();
    if (content.isEmpty || _isBlocked || _isSending) return;
    if (!_canSendMessage) { _showPremiumPopup(); return; }
    setState(() => _isSending = true);
    _msgController.clear();
    if (_wsConnected && widget.userId.isNotEmpty) {
      _sendWsMessage({'type': 'send_message', 'receiver_id': widget.userId, 'content': content});
      if (_messagesSentToday == 0) _limitResetTime = DateTime.now().add(const Duration(hours: 24));
      setState(() => _isSending = false);
    } else {
      final result = await ChatService.sendMessage(receiverId: widget.userId, content: content);
      if (!mounted) return;
      setState(() => _isSending = false);
      if (result['success']) {
        final data = result['data'];
        if (_conversationId.isEmpty && data['conversation_id'] != null) {
          setState(() => _conversationId = data['conversation_id']);
        }
        if (_messagesSentToday == 0) _limitResetTime = DateTime.now().add(const Duration(hours: 24));
        setState(() {
          _messages.add({'id': data['id'], 'sender_id': _myUserId, 'content': content, 'is_seen': false, 'created_at': data['created_at']});
          _messagesSentToday++;
        });
        _scrollToBottom();
      } else {
        showAppSnackBar(context, 'Failed to send message', isError: true);
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(_scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  void _showCallOptions() {
    showModalBottomSheet(
      context: context, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 12),
              decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
          _BottomSheetTile(icon: Icons.call_outlined, label: 'Audio Call',
              onTap: () { Navigator.pop(context); Navigator.of(context).pushNamed(AppRoutes.audioCall, arguments: {'name': widget.name, 'userId': widget.userId}); }),
          _BottomSheetTile(icon: Icons.videocam_outlined, label: 'Video Call',
              onTap: () { Navigator.pop(context); Navigator.of(context).pushNamed(AppRoutes.videoCall, arguments: {'name': widget.name, 'userId': widget.userId}); }),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _showChatOptions() {
    showModalBottomSheet(
      context: context, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 12),
              decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
          _BottomSheetTile(
              icon: _isBlocked ? Icons.check_circle_outline : Icons.block_rounded,
              label: _isBlocked ? 'Unblock User' : 'Block User',
              color: _isBlocked ? AppColors.success : AppColors.error,
              onTap: () { Navigator.pop(context); setState(() => _isBlocked = !_isBlocked);
              showAppSnackBar(context, _isBlocked ? '${widget.name} has been blocked' : '${widget.name} has been unblocked'); }),
          _BottomSheetTile(icon: Icons.flag_outlined, label: 'Report User', color: AppColors.error,
              onTap: () { Navigator.pop(context); _showReportSheet(); }),
          _BottomSheetTile(icon: Icons.delete_outline_rounded, label: 'Clear Chat', color: AppColors.error,
              onTap: () async {
                Navigator.pop(context);
                final confirm = await ConfirmDialog.show(context, title: 'Clear Chat', message: 'Delete all messages?', confirmText: 'Clear', isDanger: true);
                if (confirm == true) setState(() => _messages.clear());
              }),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _showReportSheet() {
    String selectedReason = '';
    final reasons = ['Inappropriate behavior', 'Fake profile', 'Harassment', 'Spam', 'Other'];
    showModalBottomSheet(
      context: context, backgroundColor: AppColors.white, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).padding.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2))),
            const Text('Report User', style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.black)),
            const SizedBox(height: 6),
            Text('Report ${widget.name} for:', style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500)),
            const SizedBox(height: 16),
            ...reasons.map((r) => GestureDetector(
              onTap: () => setSheet(() => selectedReason = r),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                    color: selectedReason == r ? AppColors.primaryLight : AppColors.white,
                    border: Border.all(color: selectedReason == r ? AppColors.primary : AppColors.grey200, width: 1.5),
                    borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Expanded(child: Text(r, style: TextStyle(fontFamily: 'Inter', fontSize: 13,
                      color: selectedReason == r ? AppColors.primary : AppColors.black,
                      fontWeight: selectedReason == r ? FontWeight.w600 : FontWeight.w400))),
                  if (selectedReason == r) const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 18),
                ]),
              ),
            )).toList(),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, height: 44,
                child: ElevatedButton(
                    onPressed: selectedReason.isEmpty ? null : () {
                      Navigator.pop(context);
                      showAppSnackBar(context, 'Report submitted. We will review it shortly.');
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, disabledBackgroundColor: AppColors.grey300,
                        elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    child: const Text('Submit Report', style: TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white)))),
          ]),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _channel?.sink.close();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _formatTime(String? timeStr) {
    if (timeStr == null) return '';
    try {
      DateTime dt = DateTime.parse(timeStr);
      if (!timeStr.contains('Z') && !timeStr.contains('+')) {
        dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second, dt.millisecond);
      }
      dt = dt.toLocal();
      final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
      final ampm = dt.hour < 12 ? 'AM' : 'PM';
      return '${hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
    } catch (_) { return ''; }
  }

  // ✅ Last seen format — ChatScreen AppBar ke liye
  String _formatLastSeen(String? timeStr, bool isOnline) {
    if (isOnline) return 'Online';
    if (timeStr == null) return 'last seen recently';
    try {
      DateTime dt = DateTime.parse(timeStr);
      if (!timeStr.contains('Z') && !timeStr.contains('+')) {
        dt = DateTime.utc(dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second, dt.millisecond);
      }
      dt = dt.toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inSeconds < 60) return 'just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) {
        final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
        final ampm = dt.hour < 12 ? 'AM' : 'PM';
        return 'today at ${hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
      }
      if (diff.inDays == 1) {
        final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
        final ampm = dt.hour < 12 ? 'AM' : 'PM';
        return 'yesterday at ${hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $ampm';
      }
      if (diff.inDays < 7) return '${diff.inDays} days ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) { return 'last seen recently'; }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: AppColors.primary, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.white, size: 20), onPressed: () => Navigator.of(context).pop()),
        title: Row(children: [
          CircleAvatar(radius: 17, backgroundColor: Colors.white24,
              child: Text(widget.name.isNotEmpty ? widget.name[0] : 'U',
                  style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.white))),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.name, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.white)),
            // ✅ ChatScreen mein last seen — sirf yahan
            Row(children: [
              Container(width: 6, height: 6, decoration: BoxDecoration(
                color: _wsConnected ? const Color(0xFF4CAF50) : AppColors.grey400,
                shape: BoxShape.circle,
              )),
              const SizedBox(width: 4),
              Text(
                _wsConnected ? 'Online' : 'last seen recently',
                style: TextStyle(fontFamily: 'Inter', fontSize: 11,
                    color: _wsConnected ? Colors.white70 : Colors.white54),
              ),
            ]),
          ]),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.call_outlined, color: AppColors.white, size: 22), onPressed: _showCallOptions),
          IconButton(icon: const Icon(Icons.more_vert_rounded, color: AppColors.white, size: 22), onPressed: _showChatOptions),
        ],
      ),
      body: Column(children: [
        if (_isBlocked)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 16),
            color: AppColors.error.withOpacity(0.1),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.block_rounded, size: 13, color: AppColors.error),
              const SizedBox(width: 6),
              const Text('You have blocked this user. ', style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.error)),
              GestureDetector(onTap: () => setState(() => _isBlocked = false),
                  child: const Text('Unblock', style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary, decoration: TextDecoration.underline))),
            ]),
          ),
        if (!_isPremium && _messagesSentToday > 0)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 16),
            color: _messagesSentToday >= _freeMessageLimit ? AppColors.error.withOpacity(0.1) : AppColors.primaryLight,
            child: Row(children: [
              Icon(_messagesSentToday >= _freeMessageLimit ? Icons.lock_rounded : Icons.chat_bubble_outline_rounded,
                  size: 13, color: _messagesSentToday >= _freeMessageLimit ? AppColors.error : AppColors.primary),
              const SizedBox(width: 6),
              Expanded(child: Text(
                  _messagesSentToday >= _freeMessageLimit
                      ? 'Free limit reached. ${_remainingTimeText.isNotEmpty ? '$_remainingTimeText reset hoga' : 'Upgrade karo'}'
                      : '${_freeMessageLimit - _messagesSentToday} free messages left today',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 11,
                      color: _messagesSentToday >= _freeMessageLimit ? AppColors.error : AppColors.primary,
                      fontWeight: FontWeight.w500))),
              if (_messagesSentToday >= _freeMessageLimit)
                GestureDetector(onTap: () => Navigator.of(context).pushNamed(AppRoutes.premium),
                    child: const Text('Go Premium', style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w700, decoration: TextDecoration.underline))),
            ]),
          ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
              : _messages.isEmpty
              ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(width: 60, height: 60, decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
                child: const Icon(Icons.chat_bubble_outline_rounded, color: AppColors.primary, size: 28)),
            const SizedBox(height: 12),
            Text('Say Assalamu Alaikum to ${widget.name}!',
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.grey500), textAlign: TextAlign.center),
          ]))
              : ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            itemCount: _messages.length,
            itemBuilder: (_, i) {
              final msg = _messages[i];
              final isMe = msg['sender_id'] == _myUserId;
              final content = msg['content'] ?? msg['message'] ?? msg['text'] ?? '';
              return _MsgBubble(content: content, isMe: isMe, isSeen: msg['is_seen'] == true, time: _formatTime(msg['created_at']));
            },
          ),
        ),
        if (!_isBlocked)
          Container(
            padding: EdgeInsets.fromLTRB(10, 8, 10, 8 + MediaQuery.of(context).padding.bottom),
            decoration: BoxDecoration(color: AppColors.white,
                border: const Border(top: BorderSide(color: AppColors.grey200)),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, -2))]),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: TextField(
                controller: _msgController,
                onSubmitted: (_) => _sendMessage(),
                maxLines: 4, minLines: 1,
                enabled: _canSendMessage,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: AppColors.black),
                decoration: InputDecoration(
                    hintText: _canSendMessage ? 'Type a message...' : 'Limit reached. ${_remainingTimeText.isNotEmpty ? '$_remainingTimeText reset' : 'Upgrade karo'}',
                    hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 13, color: _canSendMessage ? AppColors.grey400 : AppColors.error.withOpacity(0.6)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.grey200, width: 1.5)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.grey200, width: 1.5)),
                    disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide(color: AppColors.error.withOpacity(0.3), width: 1.5)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
                    filled: true, fillColor: const Color(0xFFF5F5F5)),
              )),
              const SizedBox(width: 8),
              GestureDetector(
                  onTap: _canSendMessage ? (_isSending ? null : _sendMessage) : _showPremiumPopup,
                  child: Container(width: 42, height: 42,
                      decoration: BoxDecoration(
                          color: _canSendMessage ? (_isSending ? AppColors.grey300 : AppColors.primary) : AppColors.error,
                          shape: BoxShape.circle),
                      child: _isSending
                          ? const Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white))
                          : Icon(_canSendMessage ? Icons.send_rounded : Icons.lock_rounded, color: AppColors.white, size: 18))),
            ]),
          )
        else
          Container(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
              color: AppColors.white,
              child: const Text('You cannot send messages to blocked users',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.grey500), textAlign: TextAlign.center)),
      ]),
    );
  }
}

// ── MSG BUBBLE ────────────────────────────────────────────────
class _MsgBubble extends StatelessWidget {
  final String content, time;
  final bool isMe, isSeen;
  const _MsgBubble({required this.content, required this.isMe, required this.isSeen, required this.time});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
              margin: const EdgeInsets.only(bottom: 2),
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                  color: isMe ? AppColors.primary : AppColors.white,
                  borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isMe ? 16 : 4), bottomRight: Radius.circular(isMe ? 4 : 16)),
                  border: isMe ? null : Border.all(color: AppColors.grey200),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4)]),
              child: Text(content, style: TextStyle(fontFamily: 'Inter', fontSize: 13, color: isMe ? AppColors.white : AppColors.black))),
          Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 4, right: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(time, style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: AppColors.grey400)),
                if (isMe) ...[
                  const SizedBox(width: 3),
                  Icon(isSeen ? Icons.done_all_rounded : Icons.done_rounded,
                      size: 12, color: isSeen ? const Color(0xFF2196F3) : AppColors.grey400),
                ],
              ])),
        ],
      ),
    );
  }
}

// ─── BLOCKED USERS ────────────────────────────────────────────
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});
  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  List<Map<String, dynamic>> _blocked = [];
  bool _isLoading = true;

  @override
  void initState() { super.initState(); _loadBlocked(); }

  Future<void> _loadBlocked() async {
    setState(() => _isLoading = true);
    try {
      final response = await ApiClient.get(ApiConstants.blockedUsers);
      if (mounted) setState(() { _blocked = List<Map<String, dynamic>>.from(response.data ?? []); _isLoading = false; });
    } catch (_) { if (mounted) setState(() => _isLoading = false); }
  }

  Future<void> _unblock(String userId) async {
    try {
      await ApiClient.post('${ApiConstants.blockUser}/$userId');
      setState(() => _blocked.removeWhere((u) => u['user_id'] == userId));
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
                    child: Text((u['full_name'] ?? 'U')[0].toUpperCase(),
                        style: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.grey600))),
                const SizedBox(width: 12),
                Expanded(child: Text(u['full_name'] ?? 'User',
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.black))),
                SizedBox(height: 32,
                    child: OutlinedButton(onPressed: () => _unblock(u['user_id'] ?? ''),
                        style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.primary, width: 1.5),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 12)),
                        child: const Text('Unblock', style: TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)))),
              ]),
            );
          }),
    );
  }
}