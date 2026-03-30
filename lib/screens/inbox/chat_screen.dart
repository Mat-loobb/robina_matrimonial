import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:flutter_sound/flutter_sound.dart' hide PlayerState;
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_view/photo_view.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';

import '../../providers/chat_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/chat_service.dart';
import '../../services/storage_service.dart';
import '../../services/api_client.dart';

// ─── CHAT SCREEN ───────────────────────────────────────────────────────────────
class ChatScreen extends StatefulWidget {
  final String name, userId, conversationId, photoUrl;
  final bool isBlocked, isOnline;
  final String lastSeen;

  const ChatScreen({
    super.key,
    this.name = '',
    this.userId = '',
    this.conversationId = '',
    this.photoUrl = '',
    this.isBlocked = false,
    this.isOnline = false,
    this.lastSeen = '',
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();
  FlutterSoundRecorder? _recorder;

  List<Map<String, dynamic>> _msgs = [];
  bool _isLoading = true;
  bool _isTyping = false;
  bool _otherTyping = false;
  bool _otherRecording = false;
  Map<String, dynamic>? _quoted;

  bool _isRecording = false;
  int _recordSecs = 0;
  Timer? _recordTimer;
  Timer? _typingTimer;
  StreamSubscription? _wsSub;

  late String _convId;
  late String _myId;
  bool _showScrollToBottom = false;

  @override
  void initState() {
    super.initState();
    _convId = widget.conversationId;
    _init();
    
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.hasClients) {
        // If we are significantly above the bottom, show the scroll-to-bottom FAB
        final isNearBottom = _scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 100;
        if (!isNearBottom && !_showScrollToBottom) {
          setState(() => _showScrollToBottom = true);
        } else if (isNearBottom && _showScrollToBottom) {
          setState(() => _showScrollToBottom = false);
        }
      }
    });
  }

  Future<void> _init() async {
    _myId = await StorageService.getUserId() ?? '';
    _recorder = FlutterSoundRecorder();
    try {
      await _recorder!.openRecorder();
    } catch (_) {}

    final cp = context.read<ChatProvider>();
    if (_convId.isNotEmpty) {
      cp.setActiveConversation(_convId);
    }

    _wsSub = cp.wsEvents.listen((msg) {
      if (!mounted) return;
      final type = msg['type'];
      final cId = msg['conversation_id'];

      if (type == 'new_message' && cId == _convId) {
        setState(() => _msgs.add(msg));
        if (msg['sender_id'] != _myId) {
          cp.sendWsMessage({'type': 'messages_seen', 'conversation_id': _convId});
        }
        _scrollToBottom();
      } else if (type == 'messages_seen' && (cId == _convId || cId == null)) {
        setState(() {
          for (var m in _msgs) {
            if (m['sender_id'] == _myId && m['status'] != 'seen') {
              m['status'] = 'seen';
            }
          }
        });
      } else if (type == 'typing' && cId == _convId) {
        setState(() => _otherTyping = true);
      } else if (type == 'stop_typing' && cId == _convId) {
        setState(() => _otherTyping = false);
      } else if (type == 'recording' && cId == _convId) {
        setState(() => _otherRecording = true);
      } else if (type == 'stop_recording' && cId == _convId) {
        setState(() => _otherRecording = false);
      } else if (type == 'message_deleted' && msg['for_everyone'] == true) {
        final mId = msg['message_id'];
        setState(() {
          for (var m in _msgs) {
            if (m['id'] == mId) m['content'] = '__deleted__';
          }
        });
      } else if (type == 'message_deleted_for_me') {
        final mId = msg['message_id'];
        setState(() {
          _msgs.removeWhere((m) => m['id'] == mId);
        });
      }
    });

    _loadMsgs();
  }

  Future<void> _loadMsgs() async {
    // Attempt to locate conversation ID if not provided initially
    if (_convId.isEmpty) {
      try {
        final r = await ApiClient.get('/chat/conversations');
        final convs = List<Map<String, dynamic>>.from(r.data ?? []);
        final found = convs.firstWhere((c) => c['other_user_id'] == widget.userId, orElse: () => <String, dynamic>{});
        if (found.isNotEmpty) {
          _convId = found['id'] ?? '';
          if (mounted) context.read<ChatProvider>().setActiveConversation(_convId);
        }
      } catch (_) {}
    }

    if (_convId.isNotEmpty) {
      try {
        final r = await ApiClient.get('/chat/messages/$_convId');
        if (mounted) {
          setState(() {
            _msgs = List<Map<String, dynamic>>.from(r.data ?? []);
            _isLoading = false;
          });
        }
        context.read<ChatProvider>().sendWsMessage({'type': 'messages_seen', 'conversation_id': _convId});
        _scrollToBottom();
      } catch (_) {
        if (mounted) setState(() => _isLoading = false);
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _onType(String text) {
    if (_convId.isEmpty) return;
    if (text.isNotEmpty && !_isTyping) {
      setState(() => _isTyping = true);
      context.read<ChatProvider>().sendWsMessage({'type': 'typing', 'conversation_id': _convId, 'user_id': _myId});
    } else if (text.isEmpty && _isTyping) {
      setState(() => _isTyping = false);
      context.read<ChatProvider>().sendWsMessage({'type': 'stop_typing', 'conversation_id': _convId, 'user_id': _myId});
    }
    
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), () {
      if (_isTyping) {
        setState(() => _isTyping = false);
        context.read<ChatProvider>().sendWsMessage({'type': 'stop_typing', 'conversation_id': _convId, 'user_id': _myId});
      }
    });
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    _onType('');

    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    final payload = {
      'receiver_id': widget.userId,
      'content': text,
      'conversation_id': _convId,
      'quote_content': _quoted?['content'],
      'quote_sender': _quoted?['sender_id'] == _myId ? 'You' : widget.name,
    };

    setState(() {
      _msgs.add({
        'id': tempId,
        'sender_id': _myId,
        'content': text,
        'status': 'sent',
        'created_at': DateTime.now().toIso8601String(),
        'quote_content': _quoted?['content'],
        'quote_sender': _quoted?['sender_id'] == _myId ? 'You' : widget.name,
      });
      _quoted = null;
    });
    _scrollToBottom();

    final ws = context.read<ChatProvider>().isConnected;
    if (ws) {
      payload['type'] = 'send_message';
      context.read<ChatProvider>().sendWsMessage(payload);
    } else {
      try {
        await ApiClient.post('/chat/send', data: payload);
      } catch (_) {}
    }
  }

  Future<void> _pickMedia(bool isVideo, {bool fromCamera = false}) async {
    final src = fromCamera ? ImageSource.camera : ImageSource.gallery;
    final f = await (isVideo ? _picker.pickVideo(source: src) : _picker.pickImage(source: src));
    if (f == null) return;
    _uploadMedia(f.path, isVideo ? 'video' : 'image');
  }

  Future<void> _recordVoice() async {
    if (_recorder == null) return;
    final status = await Permission.microphone.request();
    if (!status.isGranted) return;
    final path = '${Directory.systemTemp.path}/aud_${DateTime.now().millisecondsSinceEpoch}.aac';
    await _recorder!.startRecorder(toFile: path);
    setState(() {
      _isRecording = true;
      _recordSecs = 0;
    });
    if (_convId.isNotEmpty) {
      context.read<ChatProvider>().sendWsMessage({'type': 'recording', 'conversation_id': _convId, 'user_id': _myId});
    }
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _recordSecs++);
    });
  }

  Future<void> _stopRecord({bool cancel = false}) async {
    if (_recorder == null) return;
    _recordTimer?.cancel();
    final path = await _recorder!.stopRecorder();
    if (!mounted) return;
    
    if (_convId.isNotEmpty) {
      context.read<ChatProvider>().sendWsMessage({'type': 'stop_recording', 'conversation_id': _convId, 'user_id': _myId});
    }
    
    setState(() => _isRecording = false);
    
    if (!cancel && path != null && _recordSecs > 0) {
      _uploadMedia(path, 'audio');
    }
  }

  Future<void> _uploadMedia(String path, String type) async {
    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    setState(() => _msgs.add({
      'id': tempId,
      'sender_id': _myId,
      'content': type,
      'media_url': 'loading', // placeholder
      'media_type': type,
      'status': 'sent',
      'created_at': DateTime.now().toIso8601String()
    }));
    _scrollToBottom();

    try {
      final r = await ChatService.sendMediaMessage(receiverId: widget.userId, filePath: path, mediaType: type);
      if (r['success']) {
        setState(() {
          final idx = _msgs.indexWhere((m) => m['id'] == tempId);
          if (idx != -1) {
            _msgs[idx] = r['data'];
            // Re-assign conversation id from response in case this was the first message
            if (_convId.isEmpty && r['data']['conversation_id'] != null) {
              _convId = r['data']['conversation_id'];
              context.read<ChatProvider>().setActiveConversation(_convId);
            }
          }
        });
      }
    } catch (_) {
      setState(() => _msgs.removeWhere((m) => m['id'] == tempId));
      if (mounted) showAppSnackBar(context, 'Failed to send $type', isError: true);
    }
  }

  void _showOptions(Map<String, dynamic> msg) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.reply, color: AppColors.primary),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(context);
                setState(() => _quoted = msg);
              }
            ),
            if (msg['content'] != null && msg['content'] != '__deleted__' && msg['media_url'] == null)
              ListTile(
                leading: const Icon(Icons.copy, color: Colors.blue),
                title: const Text('Copy'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg['content']));
                  Navigator.pop(context);
                  showAppSnackBar(context, 'Message copied to clipboard');
                }
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
              title: const Text('Delete for me'),
              onTap: () async {
                final ok = await ConfirmDialog.show(context, title: 'Delete Message', message: 'Delete this message for yourself?', confirmText: 'Delete', isDanger: true);
                if (ok == true && mounted) {
                  context.read<ChatProvider>().sendWsMessage({'type': 'delete_message', 'message_id': msg['id'], 'delete_for_me': true});
                  Navigator.pop(context);
                }
              }
            ),
            if (msg['sender_id'] == _myId)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Delete for Everyone', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                onTap: () async {
                  final ok = await ConfirmDialog.show(context, title: 'Delete for Everyone', message: 'This message will be deleted for everyone in this chat.', confirmText: 'Delete', isDanger: true);
                  if (ok == true && mounted) {
                    context.read<ChatProvider>().sendWsMessage({'type': 'delete_message', 'message_id': msg['id'], 'for_everyone': true});
                    Navigator.pop(context);
                  }
                }
              ),
            const SizedBox(height: 16),
          ]
        )
      )
    );
  }

  void _clearChat() async {
    final ok = await ConfirmDialog.show(context, title: 'Clear Chat', message: 'Delete all messages? This cannot be undone.', confirmText: 'Clear', isDanger: true);
    if (ok == true) {
      try {
        await ApiClient.delete('/chat/messages/$_convId/clear');
        setState(() => _msgs.clear());
      } catch (_) {}
    }
  }

  void _reportUser() async {
    final ok = await ConfirmDialog.show(context, title: 'Report User', message: 'Are you sure you want to report this user? Our team will review the conversation.', confirmText: 'Report');
    if (ok == true) {
      try {
        await ApiClient.post('/chat/report?target_user_id=${widget.userId}');
        if (mounted) showAppSnackBar(context, 'User reported successfully');
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    context.read<ChatProvider>().clearActiveConversation();
    _typingTimer?.cancel();
    _recordTimer?.cancel();
    if (_recorder != null) {
      _recorder!.closeRecorder();
    }
    _wsSub?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ChatProvider>();
    final isOnline = cp.isUserOnline(widget.userId);
    final isBlockedByMe = cp.isBlockedByMe(widget.userId);
    final isBlockedByThem = cp.isBlockedByThem(widget.userId);

    String statusText() {
      if (_otherTyping) return 'typing...';
      if (_otherRecording) return 'recording audio...';
      if (isOnline) return 'online';
      if (widget.lastSeen.isNotEmpty) {
        try {
          final dt = DateTime.parse(widget.lastSeen).toLocal();
          final now = DateTime.now();
          if (now.difference(dt).inDays == 0 && now.day == dt.day) {
            return 'last seen today at ${dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour)}:${dt.minute.toString().padLeft(2, '0')} ${dt.hour < 12 ? 'AM' : 'PM'}';
          }
          if (now.difference(dt).inDays < 2) {
            return 'last seen yesterday at ${dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour)}:${dt.minute.toString().padLeft(2, '0')} ${dt.hour < 12 ? 'AM' : 'PM'}';
          }
          return 'last seen ${dt.day}/${dt.month}/${dt.year}';
        } catch (_) {}
      }
      return '';
    }

    return Scaffold(
      backgroundColor: const Color(0xFFE5DDD5),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        titleSpacing: 0,
        title: GestureDetector(
          onTap: () => Navigator.pushNamed(context, AppRoutes.userDetail, arguments: {'userId': widget.userId, 'name': widget.name}),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundImage: widget.photoUrl.isNotEmpty ? NetworkImage(widget.photoUrl) : null,
                backgroundColor: Colors.white24,
                child: widget.photoUrl.isEmpty ? const Icon(Icons.person, color: Colors.white, size: 20) : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.name, style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Row(
                      children: [
                        Text(statusText(), style: const TextStyle(fontSize: 12, color: Colors.white70)),
                        if (statusText().contains('online') || statusText().contains('typing') || statusText().contains('recording')) ...[
                          const SizedBox(width: 4),
                          Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle))
                              .animate(onPlay: (c) => c.repeat(reverse: true))
                              .fade(duration: 800.ms, begin: 0.2, end: 1.0)
                        ]
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.videocam, color: Colors.white),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.videoCall, arguments: {'name': widget.name, 'userId': widget.userId})
          ),
          IconButton(
            icon: const Icon(Icons.call, color: Colors.white),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.audioCall, arguments: {'name': widget.name, 'userId': widget.userId})
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onSelected: (v) {
              if (v == 'block') cp.blockUser(widget.userId);
              if (v == 'unblock') cp.unblockUser(widget.userId);
              if (v == 'report') _reportUser();
              if (v == 'clear') _clearChat();
              if (v == 'share') Share.share('Check out ${widget.name}\'s profile on Robina Matrimonial App!');
            },
            itemBuilder: (_) => [
              if (!isBlockedByMe) const PopupMenuItem(value: 'block', child: Text('Block User')),
              if (isBlockedByMe) const PopupMenuItem(value: 'unblock', child: Text('Unblock User')),
              const PopupMenuItem(value: 'report', child: Text('Report User')),
              const PopupMenuItem(value: 'clear', child: Text('Clear Chat')),
              const PopupMenuItem(value: 'share', child: Text('Share')),
            ],
          )
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(10, 10, 10, 70),
                        itemCount: _msgs.length,
                        itemBuilder: (_, i) {
                          final m = _msgs[i];
                          final isMe = m['sender_id'] == _myId;
                          final isDel = m['content'] == '__deleted__';

                          return Dismissible(
                            key: ValueKey(m['id']),
                            direction: DismissDirection.startToEnd,
                            confirmDismiss: (_) async {
                              setState(() => _quoted = m);
                              return false;
                            },
                            background: const Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(padding: EdgeInsets.only(left: 10), child: Icon(Icons.reply, color: Colors.grey))
                            ),
                            child: GestureDetector(
                              onLongPress: () => _showOptions(m),
                              child: Align(
                                alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                                child: Container(
                                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isMe ? const Color(0xFFDCF8C6) : Colors.white,
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(12),
                                      topRight: const Radius.circular(12),
                                      bottomLeft: isMe ? const Radius.circular(12) : const Radius.circular(0),
                                      bottomRight: isMe ? const Radius.circular(0) : const Radius.circular(12),
                                    ),
                                    boxShadow: [
                                      BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 2, offset: const Offset(0, 1))
                                    ]
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (m['quote_content'] != null)
                                        Container(
                                          margin: const EdgeInsets.only(bottom: 6),
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.04),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border(left: BorderSide(color: isMe ? AppColors.primaryDark : AppColors.primary, width: 4))
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(m['quote_sender'] ?? '', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isMe ? AppColors.primaryDark : AppColors.primary)),
                                              Text(m['quote_content'], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Colors.black87)),
                                            ]
                                          )
                                        ),
                                      
                                      if (isDel)
                                        const Row(mainAxisSize: MainAxisSize.min, children: [
                                          Icon(Icons.block, size: 14, color: Colors.grey),
                                          SizedBox(width: 4),
                                          Text('This message was deleted', style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey))
                                        ])
                                      else if (m['media_url'] == 'loading')
                                        const SizedBox(width: 150, height: 150, child: Center(child: CircularProgressIndicator()))
                                      else if (m['media_url'] != null)
                                        GestureDetector(
                                          onTap: () {
                                            if (m['media_type'] == 'audio') return;
                                            Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
                                              appBar: AppBar(backgroundColor: Colors.black, iconTheme: const IconThemeData(color: Colors.white)),
                                              backgroundColor: Colors.black,
                                              body: CustomPhotoView(url: m['media_url'])
                                            )));
                                          },
                                          child: m['media_type'] == 'image'
                                              ? ClipRRect(
                                                  borderRadius: BorderRadius.circular(8),
                                                  child: Image.network(m['media_url'], width: 220, height: 220, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, size: 50, color: Colors.grey))
                                                )
                                              : Container(
                                                  width: 220,
                                                  padding: const EdgeInsets.all(12),
                                                  decoration: BoxDecoration(color: Colors.black.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                                                  child: Row(
                                                    children: [
                                                      Icon(m['media_type'] == 'video' ? Icons.play_circle_fill : Icons.audiotrack, color: m['media_type'] == 'video' ? Colors.redAccent : AppColors.primary, size: 36),
                                                      const SizedBox(width: 12),
                                                      Expanded(child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Text(m['media_type'] == 'video' ? 'Video' : 'Audio Message', style: const TextStyle(color: Colors.black87, fontSize: 14, fontWeight: FontWeight.bold)),
                                                          const Text('Tap to view', style: TextStyle(color: Colors.black54, fontSize: 11)),
                                                        ],
                                                      ))
                                                    ]
                                                  )
                                                ),
                                        )
                                      else
                                        Text(m['content'] ?? '', style: const TextStyle(fontSize: 15, color: Colors.black87)),
                                        
                                      const SizedBox(height: 2),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          Text(_time(m['created_at']), style: const TextStyle(fontSize: 10, color: Colors.black54)),
                                          if (isMe) ...[
                                            const SizedBox(width: 4),
                                            Icon(
                                              m['status'] == 'sent' ? Icons.check : Icons.done_all,
                                              size: 14,
                                              color: m['status'] == 'seen' ? Colors.blue : Colors.black54
                                            )
                                          ]
                                        ]
                                      ),
                                    ]
                                  )
                                )
                              )
                            )
                          );
                        }
                      )
              ),
              if (isBlockedByMe)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  color: Colors.red.withOpacity(0.9),
                  width: double.infinity,
                  child: const Center(child: Text("You have blocked this user. Unblock to send messages.", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                )
              else if (isBlockedByThem)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  color: Colors.grey.withOpacity(0.9),
                  width: double.infinity,
                  child: const Center(child: Text("You can no longer reply to this conversation.", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                )
              else ...[
                if (_quoted != null)
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(6),
                              border: const Border(left: BorderSide(color: AppColors.primary, width: 4))
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_quoted!['sender_id'] == _myId ? 'You' : widget.name, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 12)),
                                Text(_quoted!['content'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black87, fontSize: 14)),
                              ],
                            )
                          )
                        ),
                        IconButton(icon: const Icon(Icons.close, color: Colors.grey), onPressed: () => setState(() => _quoted = null)),
                      ]
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)]
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const SizedBox(width: 8),
                              Expanded(
                                child: _isRecording
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.mic, color: Colors.red).animate(onPlay: (c) => c.repeat(reverse: true)).fade(duration: 500.ms),
                                            const SizedBox(width: 8),
                                            Text('${_recordSecs}s - Slide up to cancel ↑', style: const TextStyle(color: Colors.red, fontSize: 15)),
                                          ],
                                        )
                                      )
                                    : TextField(
                                        controller: _msgCtrl,
                                        onChanged: _onType,
                                        minLines: 1,
                                        maxLines: 5,
                                        textCapitalization: TextCapitalization.sentences,
                                        decoration: const InputDecoration(
                                          hintText: 'Message',
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(vertical: 14)
                                        ),
                                      ),
                              ),
                              if (!_isRecording && _msgCtrl.text.isEmpty) ...[
                                IconButton(
                                  icon: const Icon(Icons.attach_file, color: Colors.grey),
                                  onPressed: () {
                                    showModalBottomSheet(
                                      context: context,
                                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
                                      builder: (_) => Container(
                                        height: 160,
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          children: [
                                            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
                                            const SizedBox(height: 20),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                              children: [
                                                _attachmentBtn(Icons.image, Colors.purple, 'Gallery', () { Navigator.pop(context); _pickMedia(false); }),
                                                _attachmentBtn(Icons.camera_alt, Colors.pink, 'Camera', () { Navigator.pop(context); _pickMedia(false, fromCamera: true); }),
                                                _attachmentBtn(Icons.videocam, Colors.orange, 'Video', () { Navigator.pop(context); _pickMedia(true); }),
                                              ]
                                            ),
                                          ],
                                        )
                                      )
                                    );
                                  }
                                ),
                                IconButton(
                                  icon: const Icon(Icons.camera_alt, color: Colors.grey),
                                  onPressed: () => _pickMedia(false, fromCamera: true)
                                ),
                              ]
                            ]
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _msgCtrl.text.isNotEmpty ? _send : null,
                        onVerticalDragUpdate: _isRecording ? (details) {
                          if (details.primaryDelta! < -10) {
                            _stopRecord(cancel: true);
                          }
                        } : null,
                        onLongPress: _msgCtrl.text.isEmpty ? _recordVoice : null,
                        onLongPressUp: _msgCtrl.text.isEmpty && _isRecording ? _stopRecord : null,
                        child: Container(
                          width: 48,
                          height: 48,
                          margin: const EdgeInsets.only(bottom: 2),
                          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                          child: Icon(
                            _msgCtrl.text.isNotEmpty ? Icons.send : (_isRecording ? Icons.mic : Icons.mic_none),
                            color: Colors.white,
                            size: 24
                          ),
                        ).animate(target: _isRecording ? 1 : 0).scale(begin: const Offset(1, 1), end: const Offset(1.3, 1.3))
                      )
                    ]
                  ),
                )
              ]
            ],
          ),
          if (_showScrollToBottom)
            Positioned(
              bottom: isBlockedByMe || isBlockedByThem ? 80 : 80,
              right: 20,
              child: FloatingActionButton(
                mini: true,
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                onPressed: _scrollToBottom,
                child: const Icon(Icons.keyboard_arrow_down),
              ),
            ),
        ],
      ),
    );
  }

  Widget _attachmentBtn(IconData icon, Color color, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: color.withOpacity(0.1),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.black87)),
        ],
      ),
    );
  }

  String _time(String? s) {
    if (s == null) return '';
    try {
      final dt = DateTime.parse(s).toLocal();
      return '${dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour)}:${dt.minute.toString().padLeft(2, '0')} ${dt.hour < 12 ? 'AM' : 'PM'}';
    } catch (_) {
      return '';
    }
  }
}

class CustomPhotoView extends StatelessWidget {
  final String url;
  const CustomPhotoView({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: PhotoView(
        imageProvider: NetworkImage(url),
        backgroundDecoration: const BoxDecoration(color: Colors.black),
      )
    );
  }
}
