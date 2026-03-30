import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../services/storage_service.dart';
import '../services/api_client.dart';
import '../utils/app_constants.dart';

class ChatProvider extends ChangeNotifier {
  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _reconnectTimer;
  Timer? _pingTimer;
  bool _disposed = false;

  bool _isConnected = false;
  bool _isLoadingConversations = false;
  int _missedCallsCount = 0;
  String _searchQuery = '';
  String _activeConversationId = '';
  String _myUserId = '';

  List<Map<String, dynamic>> _conversations = [];
  Set<String> _onlineUserIds = {};
  Set<String> _blockedByMe = {};
  Set<String> _blockedByThem = {};

  final StreamController<Map<String, dynamic>> _eventController =
      StreamController<Map<String, dynamic>>.broadcast();

  bool get isConnected => _isConnected;
  bool get isLoadingConversations => _isLoadingConversations;
  int get missedCallsCount => _missedCallsCount;
  String get activeConversationId => _activeConversationId;
  Stream<Map<String, dynamic>> get wsEvents => _eventController.stream;
  Set<String> get onlineUserIds => Set.from(_onlineUserIds);
  Set<String> get blockedByMe => Set.from(_blockedByMe);
  Set<String> get blockedByThem => Set.from(_blockedByThem);

  List<Map<String, dynamic>> get conversations => List.from(_conversations);

  List<Map<String, dynamic>> get filteredConversations {
    final q = _searchQuery.toLowerCase();
    if (q.isEmpty) return conversations;
    return _conversations
        .where((c) =>
            (c['other_user_name'] ?? '').toString().toLowerCase().contains(q))
        .toList();
  }

  List<Map<String, dynamic>> get unreadConversations =>
      _conversations.where((c) => (c['unread_count'] ?? 0) > 0).toList();

  int get unreadCount =>
      _conversations.fold(0, (sum, c) => sum + ((c['unread_count'] ?? 0) as int));

  String get searchQuery => _searchQuery;

  set searchQuery(String v) {
    _searchQuery = v;
    notifyListeners();
  }

  void setActiveConversation(String id) {
    _activeConversationId = id;
    // Mark as read locally
    final idx = _conversations.indexWhere((c) => c['id'] == id);
    if (idx != -1 && (_conversations[idx]['unread_count'] ?? 0) > 0) {
      _conversations[idx] = Map<String, dynamic>.from(_conversations[idx])
        ..['unread_count'] = 0;
      notifyListeners();
    }
  }

  void clearActiveConversation() {
    _activeConversationId = '';
  }

  bool isUserOnline(String userId) => _onlineUserIds.contains(userId);

  bool isBlockedByMe(String userId) => _blockedByMe.contains(userId);
  bool isBlockedByThem(String userId) => _blockedByThem.contains(userId);

  Future<void> connectWs() async {
    if (_disposed) return;
    _reconnectTimer?.cancel();

    _myUserId = await StorageService.getUserId() ?? '';
    final token = await StorageService.getToken();
    if (token == null || token.isEmpty) return;

    final wsUrl = AppConstants.baseUrl
        .replaceFirst('https://', 'wss://')
        .replaceFirst('http://', 'ws://');

    try {
      _channel =
          WebSocketChannel.connect(Uri.parse('$wsUrl/chat/ws?token=$token'));
      _sub = _channel!.stream.listen(
        _onData,
        onError: (_) => _scheduleReconnect(),
        onDone: _scheduleReconnect,
        cancelOnError: false,
      );
      _isConnected = true;
      notifyListeners();

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        sendWsMessage({'type': 'ping'});
      });
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _onData(dynamic raw) {
    try {
      final msg = json.decode(raw.toString()) as Map<String, dynamic>;
      final type = msg['type'] as String? ?? '';

      if (type == 'pong') return;

      // Emit to all listeners (chat screen, call screen, etc.)
      if (!_disposed) _eventController.add(msg);

      if (type == 'new_message') {
        _handleNewMessage(msg);
      } else if (type == 'messages_seen') {
        _handleMessagesSeen(msg);
      } else if (type == 'user_online') {
        final uid = msg['user_id']?.toString() ?? '';
        if (uid.isNotEmpty) {
          _onlineUserIds.add(uid);
          _updateConvOnlineStatus(uid, true, null);
        }
      } else if (type == 'user_offline') {
        final uid = msg['user_id']?.toString() ?? '';
        if (uid.isNotEmpty) {
          _onlineUserIds.remove(uid);
          _updateConvOnlineStatus(uid, false, msg['last_seen']);
        }
      } else if (type == 'user_blocked') {
        // Someone blocked me — reload conversations
        loadConversations();
      } else if (type == 'user_unblocked') {
        loadConversations();
      }
    } catch (_) {}
  }

  void _handleNewMessage(Map<String, dynamic> msg) {
    final convId = msg['conversation_id']?.toString() ?? '';
    final senderId = msg['sender_id']?.toString() ?? '';
    final isFromMe = senderId == _myUserId;

    final idx = _conversations.indexWhere((c) => c['id'] == convId);
    final content = msg['content'] ?? '';

    if (idx != -1) {
      final c = Map<String, dynamic>.from(_conversations[idx]);
      c['last_message'] = content;
      c['last_message_time'] = msg['created_at'] ?? '';
      c['last_message_type'] = msg['media_type'];
      // Only increment unread if: not from me AND user is not in this conv
      if (!isFromMe && convId != _activeConversationId) {
        c['unread_count'] = ((c['unread_count'] ?? 0) as int) + 1;
      }
      _conversations.removeAt(idx);
      _conversations.insert(0, c);
    } else {
      // New conversation — reload
      loadConversations();
    }
    notifyListeners();
  }

  void _handleMessagesSeen(Map<String, dynamic> msg) {
    notifyListeners();
  }

  void _updateConvOnlineStatus(String userId, bool isOnline, dynamic lastSeen) {
    bool changed = false;
    for (final c in _conversations) {
      if (c['other_user_id']?.toString() == userId) {
        c['is_online'] = isOnline;
        if (!isOnline && lastSeen != null) c['last_seen'] = lastSeen;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void sendWsMessage(Map<String, dynamic> data) {
    if (_channel != null && _isConnected) {
      try {
        _channel!.sink.add(json.encode(data));
      } catch (_) {}
    }
  }

  void disconnectWs() {
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    _isConnected = false;
    notifyListeners();
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _isConnected = false;
    notifyListeners();
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      if (!_disposed) connectWs();
    });
  }

  Future<void> loadConversations() async {
    _isLoadingConversations = true;
    notifyListeners();
    try {
      final r = await ApiClient.get('/chat/conversations');
      if (r.data is List) {
        _conversations = List<Map<String, dynamic>>.from(r.data);

        // Sync online status from WS state
        for (final c in _conversations) {
          final uid = c['other_user_id']?.toString() ?? '';
          c['is_online'] = _onlineUserIds.contains(uid);
        }

        // Rebuild blocked set
        _blockedByMe = _conversations
            .where((c) => c['blocked_by_me'] == true)
            .map((c) => c['other_user_id']?.toString() ?? '')
            .toSet();

        _blockedByThem = _conversations
            .where((c) => c['blocked_me'] == true)
            .map((c) => c['other_user_id']?.toString() ?? '')
            .toSet();
      }
    } catch (_) {}
    _isLoadingConversations = false;
    notifyListeners();
  }

  void markConversationAsRead(String convId) {
    final idx = _conversations.indexWhere((c) => c['id'] == convId);
    if (idx != -1 && (_conversations[idx]['unread_count'] ?? 0) > 0) {
      _conversations[idx] = Map<String, dynamic>.from(_conversations[idx])
        ..['unread_count'] = 0;
      notifyListeners();
    }
  }

  void removeConversation(String convId) {
    _conversations.removeWhere((c) => c['id'] == convId);
    notifyListeners();
  }

  Future<void> blockUser(String userId) async {
    try {
      await ApiClient.post('/chat/block?target_user_id=$userId');
      _blockedByMe.add(userId);
      loadConversations();
    } catch (_) {}
  }

  Future<void> unblockUser(String userId) async {
    try {
      await ApiClient.post('/chat/unblock?target_user_id=$userId');
      _blockedByMe.remove(userId);
      loadConversations();
    } catch (_) {}
  }

  Future<void> fetchMissedCallsCount() async {
    try {
      final r = await ApiClient.get('/calls/history');
      if (r.data is List) {
        final calls = r.data as List;
        _missedCallsCount = calls
            .where((c) =>
                c['is_missed'] == true &&
                c['is_outgoing'] == false &&
                c['is_seen'] == false)
            .length;
        notifyListeners();
      }
    } catch (_) {}
  }

  void clearMissedCallsBadge() {
    _missedCallsCount = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    disconnectWs();
    _eventController.close();
    super.dispose();
  }
}
