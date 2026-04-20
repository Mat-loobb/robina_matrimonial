import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../services/storage_service.dart';
import '../services/api_client.dart';
import '../utils/app_constants.dart';

class ChatProvider extends ChangeNotifier {
  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _reconnectTimer;
  Timer? _pingTimer;
  Timer? _onlineRefreshTimer;
  bool _disposed = false;

  bool _isConnected = false;
  bool _isLoadingConversations = false;
  String _searchQuery = '';
  String _activeConversationId = '';
  String _myUserId = '';

  List<Map<String, dynamic>> _conversations = [];
  Set<String> _onlineUserIds = {};
  Set<String> _blockedByMe = {};
  Set<String> _blockedByThem = {};
  Map<String, String> _userStatus = {};
  Map<String, String> _userLastSeen = {};
  Map<String, String> _userPhotos = {};

  final Set<String> _readConversationIds = {};

  final StreamController<Map<String, dynamic>> _eventController =
  StreamController<Map<String, dynamic>>.broadcast();

  bool get isConnected => _isConnected;
  bool get isLoadingConversations => _isLoadingConversations;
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

  // ✅ Safe notifyListeners — widget tree lock hone pe crash nahi karta
  void _safeNotify() {
    if (_disposed) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) notifyListeners();
    });
  }

  void setActiveConversation(String id) {
    if (id.isEmpty) {
      _activeConversationId = '';
      return;
    }
    _activeConversationId = id;
    _readConversationIds.add(id);

    final idx = _conversations.indexWhere((c) => c['id'].toString() == id);
    if (idx != -1) {
      if ((_conversations[idx]['unread_count'] ?? 0) > 0) {
        _conversations[idx] = Map<String, dynamic>.from(_conversations[idx])
          ..['unread_count'] = 0;
      }
    }

    sendWsMessage({'type': 'set_active_conversation', 'conversation_id': id});
    sendWsMessage({'type': 'messages_seen', 'conversation_id': id});
    _markAsReadRest(id);
    notifyListeners();
  }

  Future<void> _markAsReadRest(String convId) async {
    if (convId.isEmpty) return;
    try {
      await ApiClient.post('/chat/conversations/$convId/read');
    } catch (_) {}
  }

  void clearActiveConversation() {
    if (_activeConversationId.isNotEmpty) {
      sendWsMessage({
        'type': 'set_active_conversation',
        'conversation_id': '',
      });
    }
    _activeConversationId = '';
    // ✅ FIX: dispose() ke waqt widget tree locked hoti hai — safe notify use karo
    _safeNotify();
  }

  bool isUserOnline(String userId) => _onlineUserIds.contains(userId);
  bool isBlockedByMe(String userId) => _blockedByMe.contains(userId);
  bool isBlockedByThem(String userId) => _blockedByThem.contains(userId);
  String getUserStatus(String userId) => _userStatus[userId] ?? '';
  String getUserLastSeen(String userId) => _userLastSeen[userId] ?? '';
  String getUserPhoto(String userId) => _userPhotos[userId] ?? '';

  Future<void> connectWs() async {
    if (_disposed) return;
    _reconnectTimer?.cancel();

    // ✅ FIX: Har baar fresh token lo — logout/login ke baad naya token mile
    _myUserId = await StorageService.getUserId() ?? '';
    final token = await StorageService.getToken();
    if (token == null || token.isEmpty) {
      debugPrint('❌ WS: No token — not connecting');
      return;
    }

    // ✅ FIX: ApiClient ko bhi fresh token se update karo


    await _closeExisting();

    final wsUrl = AppConstants.baseUrl
        .replaceFirst('https://', 'wss://')
        .replaceFirst('http://', 'ws://');

    debugPrint('🔌 WS connecting: $wsUrl/chat/ws (user: $_myUserId)');

    try {
      _channel = WebSocketChannel.connect(
          Uri.parse('$wsUrl/chat/ws?token=$token'));

      await _channel!.ready.timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw Exception('WS timeout'),
      );

      debugPrint('✅ WS connected!');

      _sub = _channel!.stream.listen(
            (data) {
          debugPrint('📨 WS: $data');
          _onData(data);
        },
        onError: (e) {
          debugPrint('❌ WS error: $e');
          _scheduleReconnect();
        },
        onDone: () {
          debugPrint('🔴 WS closed');
          _scheduleReconnect();
        },
        cancelOnError: false,
      );

      _isConnected = true;
      notifyListeners();

      // Ping har 20 seconds
      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (_isConnected) sendWsMessage({'type': 'ping'});
      });

      // Online users fetch
      await _fetchOnlineUsers();

      // Reconnect pe active conversation restore
      if (_activeConversationId.isNotEmpty) {
        sendWsMessage({
          'type': 'set_active_conversation',
          'conversation_id': _activeConversationId,
        });
      }

      // Har 15 second mein online users refresh
      _onlineRefreshTimer?.cancel();
      _onlineRefreshTimer =
          Timer.periodic(const Duration(seconds: 15), (_) {
            if (!_disposed) _fetchOnlineUsers();
          });
    } catch (e) {
      debugPrint('❌ WS connect failed: $e');
      _isConnected = false;
      notifyListeners();
      _scheduleReconnect();
    }
  }

  Future<void> _closeExisting() async {
    _pingTimer?.cancel();
    _onlineRefreshTimer?.cancel();
    await _sub?.cancel();
    _sub = null;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    _isConnected = false;
  }

  Future<void> _fetchOnlineUsers() async {
    try {
      final r = await ApiClient.get('/chat/online-users');
      if (r.data != null && r.data['online_user_ids'] is List) {
        final List<String> onlineIds =
        List<String>.from(r.data['online_user_ids']);
        onlineIds.remove(_myUserId);
        debugPrint('👥 Online users (REST): $onlineIds');

        _onlineUserIds = onlineIds.toSet();
        _syncConversationsOnlineStatus();
      }
    } catch (e) {
      debugPrint('❌ fetchOnlineUsers error: $e');
    }
  }

  void _syncConversationsOnlineStatus() {
    bool changed = false;
    for (int i = 0; i < _conversations.length; i++) {
      final uid = _conversations[i]['other_user_id']?.toString() ?? '';
      if (uid.isNotEmpty) {
        final shouldBeOnline = _onlineUserIds.contains(uid);
        if (_conversations[i]['is_online'] != shouldBeOnline) {
          _conversations[i] = Map<String, dynamic>.from(_conversations[i])
            ..['is_online'] = shouldBeOnline;
          changed = true;
        }
      }
    }
    if (changed && !_disposed) notifyListeners();
  }

  void _onData(dynamic raw) {
    try {
      final msg = json.decode(raw.toString()) as Map<String, dynamic>;
      final type = msg['type'] as String? ?? '';

      if (type == 'pong') return;
      if (!_disposed) _eventController.add(msg);

      if (type == 'new_message') {
        _handleNewMessage(msg);

      } else if (type == 'online_users_list') {
        // Backend ne connect pe bataya kaunse users already online hain
        final uids = List<String>.from(msg['user_ids'] ?? []);
        debugPrint('📋 online_users_list: $uids');
        for (final uid in uids) {
          if (uid != _myUserId) _onlineUserIds.add(uid);
        }
        _syncConversationsOnlineStatus();

      } else if (type == 'messages_seen') {
        final cId = msg['conversation_id']?.toString();
        debugPrint('👁 messages_seen conv: $cId');
        if (cId != null) {
          final idx =
          _conversations.indexWhere((c) => c['id'].toString() == cId);
          if (idx != -1) {
            _conversations[idx] =
            Map<String, dynamic>.from(_conversations[idx])
              ..['unread_count'] = 0;
          }
          _readConversationIds.remove(cId);
        }
        notifyListeners();

      } else if (type == 'user_online') {
        final uid = msg['user_id']?.toString() ?? '';
        debugPrint('🟢 user_online: $uid');
        if (uid.isNotEmpty && uid != _myUserId) {
          _onlineUserIds.add(uid);
          _updateConvOnlineStatus(uid, true, null);
        }

      } else if (type == 'user_offline') {
        final uid = msg['user_id']?.toString() ?? '';
        debugPrint('🔴 user_offline: $uid');
        if (uid.isNotEmpty) {
          _onlineUserIds.remove(uid);
          final ls = msg['last_seen']?.toString() ?? '';
          if (ls.isNotEmpty) _userLastSeen[uid] = ls;
          _updateConvOnlineStatus(uid, false, msg['last_seen']);
        }

      } else if (type == 'typing' ||
          type == 'recording' ||
          type == 'stop_typing' ||
          type == 'stop_recording') {
        _handleStatusEvents(type, msg);
      }
    } catch (e) {
      debugPrint('❌ _onData error: $e');
    }
  }

  void _handleStatusEvents(String type, Map<String, dynamic> msg) {
    final uid = msg['user_id']?.toString() ?? '';
    if (type.startsWith('stop_')) {
      _updateUserStatus(uid, '');
    } else {
      _updateUserStatus(uid, type);
    }
  }

  void _handleNewMessage(Map<String, dynamic> msg) {
    final convId = msg['conversation_id']?.toString() ?? '';
    final senderId = msg['sender_id']?.toString() ?? '';
    final isFromMe = senderId == _myUserId;
    debugPrint('💬 msg from ${isFromMe ? "ME" : senderId} status:${msg['status']}');

    if (!isFromMe) _updateUserStatus(senderId, '');
    if (!isFromMe) _readConversationIds.remove(convId);

    final idx = _conversations.indexWhere((c) => c['id'].toString() == convId);
    if (idx != -1) {
      final c = Map<String, dynamic>.from(_conversations[idx]);
      c['last_message'] = msg['content'] ?? '';
      c['last_message_time'] = msg['created_at'] ?? '';
      c['last_message_type'] = msg['media_type'];

      if (!isFromMe && convId != _activeConversationId) {
        c['unread_count'] = ((c['unread_count'] ?? 0) as int) + 1;
      } else if (!isFromMe && convId == _activeConversationId) {
        c['unread_count'] = 0;
        _readConversationIds.add(convId);
        sendWsMessage({'type': 'messages_seen', 'conversation_id': convId});
        _markAsReadRest(convId);
      }

      _conversations.removeAt(idx);
      _conversations.insert(0, c);
    } else {
      loadConversations();
    }
    notifyListeners();
  }

  void _updateConvOnlineStatus(String userId, bool isOnline, dynamic lastSeen) {
    bool changed = false;
    for (int i = 0; i < _conversations.length; i++) {
      if (_conversations[i]['other_user_id']?.toString() == userId) {
        _conversations[i] = Map<String, dynamic>.from(_conversations[i])
          ..['is_online'] = isOnline;
        if (!isOnline && lastSeen != null) {
          _conversations[i]['last_seen'] = lastSeen;
          final ls = lastSeen?.toString() ?? '';
          if (ls.isNotEmpty) _userLastSeen[userId] = ls;
        }
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void _updateUserStatus(String userId, String status) {
    if (userId.isEmpty) return;
    if (_userStatus[userId] == status) return;
    if (status.isEmpty) {
      _userStatus.remove(userId);
    } else {
      _userStatus[userId] = status;
    }
    notifyListeners();
  }

  void sendWsMessage(Map<String, dynamic> data) {
    if (_channel != null && _isConnected) {
      try {
        _channel!.sink.add(json.encode(data));
        if (data['type'] != 'ping') {
          debugPrint('📤 WS sent: ${data['type']}');
        }
      } catch (e) {
        debugPrint('❌ sendWsMessage error: $e');
      }
    }
  }

  void disconnectWs() {
    _pingTimer?.cancel();
    _onlineRefreshTimer?.cancel();
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    _isConnected = false;
    // ✅ Clear online users on disconnect/logout
    _onlineUserIds.clear();
    notifyListeners();
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _isConnected = false;
    _pingTimer?.cancel();
    _onlineRefreshTimer?.cancel();
    notifyListeners();
    debugPrint('🔄 Reconnecting in 5s...');
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      if (!_disposed) connectWs();
    });
  }

  Future<void> loadConversations() async {
    if (_isLoadingConversations) return;
    _isLoadingConversations = true;
    notifyListeners();
    try {
      final r = await ApiClient.get('/chat/conversations');
      if (r.data is List) {
        final List<Map<String, dynamic>> newList =
        List<Map<String, dynamic>>.from(r.data);

        for (int i = 0; i < newList.length; i++) {
          final cId = newList[i]['id'].toString();

          if (cId == _activeConversationId ||
              _readConversationIds.contains(cId)) {
            newList[i] = Map<String, dynamic>.from(newList[i])
              ..['unread_count'] = 0;
          }

          final uid = newList[i]['other_user_id']?.toString() ?? '';
          final serverOnline = newList[i]['is_online'] == true;
          final wsOnline = _onlineUserIds.contains(uid);
          newList[i]['is_online'] = serverOnline || wsOnline;

          final photo = newList[i]['other_user_photo']?.toString() ?? '';
          if (photo.isNotEmpty) _userPhotos[uid] = photo;
          final ls = newList[i]['last_seen']?.toString() ?? '';
          if (ls.isNotEmpty) _userLastSeen[uid] = ls;
        }

        _conversations = newList;
        _blockedByMe = _conversations
            .where((c) => c['blocked_by_me'] == true)
            .map((c) => c['other_user_id']?.toString() ?? '')
            .toSet();
        _blockedByThem = _conversations
            .where((c) => c['blocked_by_them'] == true)
            .map((c) => c['other_user_id']?.toString() ?? '')
            .toSet();
      }
    } catch (e) {
      debugPrint('❌ loadConversations: $e');
    }
    _isLoadingConversations = false;
    notifyListeners();
  }

  void markConversationAsRead(String convId) {
    if (convId.isEmpty) return;
    _readConversationIds.add(convId);

    final idx = _conversations.indexWhere((c) => c['id'].toString() == convId);
    if (idx != -1) {
      if ((_conversations[idx]['unread_count'] ?? 0) > 0) {
        _conversations[idx] = Map<String, dynamic>.from(_conversations[idx])
          ..['unread_count'] = 0;
        notifyListeners();
      }
    }
    sendWsMessage({'type': 'messages_seen', 'conversation_id': convId});
    _markAsReadRest(convId);
  }

  void removeConversation(String convId) {
    _conversations.removeWhere((c) => c['id'].toString() == convId);
    _readConversationIds.remove(convId);
    notifyListeners();
  }

  // ✅ Login ke baad call karo — fresh token se reconnect
  Future<void> onLogin() async {
    _onlineUserIds.clear();
    _conversations.clear();
    _readConversationIds.clear();
    _userStatus.clear();
    _userLastSeen.clear();
    await connectWs();
  }

  // ✅ Logout ke baad call karo — sab clear karo
  void onLogout() {
    _onlineUserIds.clear();
    _conversations.clear();
    _readConversationIds.clear();
    _userStatus.clear();
    _userLastSeen.clear();
    _userPhotos.clear();
    _activeConversationId = '';
    _myUserId = '';
    disconnectWs();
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

  @override
  void dispose() {
    _disposed = true;
    _onlineRefreshTimer?.cancel();
    disconnectWs();
    _eventController.close();
    super.dispose();
  }
}