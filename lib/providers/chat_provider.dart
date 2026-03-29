import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../services/chat_service.dart';
import '../services/api_client.dart';
import '../utils/api_constants.dart';

class ChatProvider extends ChangeNotifier {
  WebSocketChannel? _ws;
  StreamSubscription? _wsSub;
  bool _isConnected = false;

  // Broadcast for raw events
  final StreamController<Map<String, dynamic>> _wsEvents = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get wsEvents => _wsEvents.stream;

  
  List<Map<String, dynamic>> conversations = [];
  bool isLoadingConversations = true;
  String searchQuery = '';
  int missedCallsCount = 0;

  
  String? activeConversationId;
  List<Map<String, dynamic>> currentMessages = [];
  bool isOtherUserTyping = false;
  bool isOtherUserRecording = false;

  bool get isConnected => _isConnected;

  // Load conversations once
  Future<void> loadConversations() async {
    isLoadingConversations = true;
    notifyListeners();

    final result = await ChatService.getConversations();
    if (result['success']) {
      conversations = List<Map<String, dynamic>>.from(result['data'] ?? []);
    }
    isLoadingConversations = false;
    sortConversations();
    notifyListeners();
  }

  // Load missed calls count
  Future<void> fetchMissedCallsCount() async {
    try {
      final r = await ApiClient.get('/calls/history');
      final calls = List.from(r.data ?? []);
      missedCallsCount = calls.where((c) =>
          c['status'] == 'missed' &&
          c['is_outgoing'] == false &&
          (c['is_seen'] == false || c['is_seen'] == null)).length;
      notifyListeners();
    } catch (_) {}
  }

  void clearMissedCallsBadge() {
    if (missedCallsCount > 0) {
      missedCallsCount = 0;
      notifyListeners();
      try { ApiClient.post(ApiConstants.callMarkSeen); } catch (_) {}
    }
  }

  // Set active chat (called when entering ChatScreen)
  void setActiveConversation(String? conversationId) {
    activeConversationId = conversationId;
    if (conversationId == null) {
      currentMessages.clear();
      isOtherUserTyping = false;
      isOtherUserRecording = false;
    }
    notifyListeners();
  }

  void markConversationAsRead(String id) {
    for (var c in conversations) {
      if (c['id']?.toString() == id) c['unread_count'] = 0;
    }
    notifyListeners();
  }

  void removeConversation(String id) {
    conversations.removeWhere((c) => c['id']?.toString() == id);
    notifyListeners();
  }

  void setCurrentMessages(List<Map<String, dynamic>> messages) {
    currentMessages = messages;
    notifyListeners();
  }

  void appendMessage(Map<String, dynamic> message) {
    currentMessages.add(message);
    notifyListeners();
  }

  // Socket Connection
  Future<void> connectWs() async {
    if (_isConnected) return;
    try {
      final url = await ChatService.getWsUrl();
      _ws = WebSocketChannel.connect(Uri.parse(url));
      _wsSub = _ws!.stream.listen(_onMessageReceived, onError: (_) {
        _isConnected = false;
        notifyListeners();
        _reconnect();
      }, onDone: () {
        _isConnected = false;
        notifyListeners();
        _reconnect();
      });
      _isConnected = true;
      notifyListeners();
    } catch (_) {
      _reconnect();
    }
  }

  void _reconnect() {
    Future.delayed(const Duration(seconds: 5), () => connectWs());
  }

  void disposeWs() {
    _wsSub?.cancel();
    _ws?.sink.close();
    _wsEvents.close();
    _isConnected = false;
  }

  // Send message to WS
  void sendWsMessage(Map<String, dynamic> data) {
    if (_isConnected && _ws != null) {
      _ws!.sink.add(jsonEncode(data));
    }
  }

  // WS Event Handler
  void _onMessageReceived(dynamic raw) {
    try {
      final msg = jsonDecode(raw as String);
      _wsEvents.add(msg); // BROADCAST TO ANY SCREEN
      
      final type = msg['type'] as String? ?? '';

      if (type == 'connected') {
        _isConnected = true;
        notifyListeners();
      } else if (type == 'new_message') {
        _handleNewMessage(msg);
      } else if (type == 'user_online' || type == 'user_offline') {
        final uid = msg['user_id']?.toString() ?? '';
        final isOnline = type == 'user_online';
        bool updated = false;

        // Update Inbox list
        for (var c in conversations) {
          if (c['other_user_id']?.toString() == uid) {
            c['is_online'] = isOnline;
            if (!isOnline) c['last_seen'] = msg['last_seen'];
            updated = true;
          }
        }
        if (updated) sortConversations();
        notifyListeners();
      } else if (type == 'typing' || type == 'recording') {
        final cid = msg['conversation_id']?.toString() ?? '';
        if (activeConversationId != null && activeConversationId == cid) {
          if (type == 'typing') isOtherUserTyping = true;
          if (type == 'recording') isOtherUserRecording = true;
          notifyListeners();
        }
      } else if (type == 'stop_typing') {
        final cid = msg['conversation_id']?.toString() ?? '';
        if (activeConversationId != null && activeConversationId == cid) {
          isOtherUserTyping = false;
          // Could also stop recording, usually backend sends stop_typing for both or specific stop_recording
          isOtherUserRecording = false; 
          notifyListeners();
        }
      } else if (type == 'incoming_call') {
        // We rely purely on Firebase Messaging CallKit for incoming calls now to prevent double screen collision.
      }
    } catch (_) {}
  }

  void _handleNewMessage(Map<String, dynamic> msg) {
    final cid = msg['conversation_id']?.toString();
    if (activeConversationId != null && activeConversationId == cid) {
      currentMessages.add(msg);
    } else {
      // Unread count badhao aur last message update karo
      for (var c in conversations) {
        if (c['id']?.toString() == cid) {
          c['unread_count'] = (c['unread_count'] ?? 0) + 1;
          c['last_message'] = msg['content'] ?? msg['media_url'] ?? 'Message';
          c['last_message_time'] = msg['created_at'];
        }
      }
    }
    // In-memory update karo aur sort karo — har message pe API call se bachao
    sortConversations();
    notifyListeners();
  }

  void sortConversations() {
    conversations.sort((a, b) {
      final ao = a['is_online'] == true ? 1 : 0;
      final bo = b['is_online'] == true ? 1 : 0;
      if (ao != bo) return bo - ao; // Online goes first

      final at = a['last_message_time'] ?? a['updated_at'] ?? '';
      final bt = b['last_message_time'] ?? b['updated_at'] ?? '';
      return bt.compareTo(at); // Most recent second
    });
  }

  // Getters for filtered lists
  List<Map<String, dynamic>> get filteredConversations {
    if (searchQuery.isEmpty) return conversations;
    return conversations
        .where((c) => (c['other_user_name'] ?? '').toString().toLowerCase().contains(searchQuery.toLowerCase()))
        .toList();
  }

  List<Map<String, dynamic>> get unreadConversations {
    return filteredConversations.where((c) => (c['unread_count'] ?? 0) > 0).toList();
  }

  int get unreadCount => conversations.where((c) => (c['unread_count'] ?? 0) > 0).length;
}
