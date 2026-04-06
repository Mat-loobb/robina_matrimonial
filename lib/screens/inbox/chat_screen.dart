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
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';

import '../../providers/chat_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_constants.dart';
import '../../widgets/common_widgets.dart';
import '../../services/chat_service.dart';
import '../../services/storage_service.dart';
import '../../services/api_client.dart';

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
  ChatProvider? _chatProvider;

  late String _convId;
  late String _myId;
  bool _showScrollBtn = false;

  @override
  void initState() {
    super.initState();
    _convId = widget.conversationId;
    _init();
    _scrollCtrl.addListener(() {
      if (!_scrollCtrl.hasClients) return;
      final nearBottom =
          _scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 150;
      if (!nearBottom && !_showScrollBtn) setState(() => _showScrollBtn = true);
      if (nearBottom && _showScrollBtn) setState(() => _showScrollBtn = false);
    });
  }

  Future<void> _init() async {
    _myId = await StorageService.getUserId() ?? '';
    _recorder = FlutterSoundRecorder();
    try { await _recorder!.openRecorder(); } catch (_) {}
    if (!mounted) return;

    _chatProvider = context.read<ChatProvider>();
    if (_convId.isNotEmpty) _chatProvider!.setActiveConversation(_convId);

    _wsSub = _chatProvider!.wsEvents.listen((msg) {
      if (!mounted) return;
      final type = msg['type'];
      final cId = msg['conversation_id']?.toString();

      if (type == 'new_message' && cId == _convId) {
        setState(() {
          final tempIdx = _msgs.indexWhere((m) =>
          m['id'].toString().startsWith('temp_') &&
              m['content'] == msg['content'] &&
              m['sender_id'] == msg['sender_id']);
          if (tempIdx != -1) {
            _msgs[tempIdx] = msg;
          } else {
            _msgs.add(msg);
          }
        });
        if (msg['sender_id'] != _myId) {
          _chatProvider!.sendWsMessage(
              {'type': 'messages_seen', 'conversation_id': _convId});
        }
        _scrollToBottom();
      } else if (type == 'messages_seen') {
        setState(() {
          for (var m in _msgs) {
            if (m['sender_id'] == _myId) m['status'] = 'seen';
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
        setState(() {
          for (var m in _msgs) {
            if (m['id'] == msg['message_id']) m['content'] = '__deleted__';
          }
        });
      } else if (type == 'message_deleted_for_me') {
        setState(() => _msgs.removeWhere((m) => m['id'] == msg['message_id']));
      }
    });

    _loadMsgs();
  }

  Future<void> _loadMsgs() async {
    if (_convId.isEmpty) {
      try {
        final r = await ApiClient.get('/chat/conversations');
        final convs = List<Map<String, dynamic>>.from(r.data ?? []);
        final found = convs.firstWhere(
                (c) => c['other_user_id'] == widget.userId,
            orElse: () => {});
        if (found.isNotEmpty) {
          _convId = found['id'] ?? '';
          if (mounted) _chatProvider!.setActiveConversation(_convId);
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
        _chatProvider!.sendWsMessage(
            {'type': 'messages_seen', 'conversation_id': _convId});
        _scrollToBottom();
      } catch (_) {
        if (mounted) setState(() => _isLoading = false);
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _scrollToBottom() {
    if (!mounted) return;
    Future.delayed(const Duration(milliseconds: 200), () {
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
      _chatProvider!.sendWsMessage(
          {'type': 'typing', 'conversation_id': _convId, 'user_id': _myId});
    } else if (text.isEmpty && _isTyping) {
      setState(() => _isTyping = false);
      _chatProvider!.sendWsMessage(
          {'type': 'stop_typing', 'conversation_id': _convId, 'user_id': _myId});
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 3), () {
      if (_isTyping && mounted) {
        setState(() => _isTyping = false);
        _chatProvider!.sendWsMessage(
            {'type': 'stop_typing', 'conversation_id': _convId, 'user_id': _myId});
      }
    });
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    _onType('');

    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    final quotedContent = _quoted?['content'];
    final quotedSender = _quoted?['sender_id'] == _myId ? 'You' : widget.name;

    setState(() {
      _msgs.add({
        'id': tempId,
        'sender_id': _myId,
        'content': text,
        'status': 'sent',
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'quote_content': quotedContent,
        'quote_sender': quotedSender,
      });
      _quoted = null;
    });
    _scrollToBottom();

    final payload = {
      'receiver_id': widget.userId,
      'content': text,
      'conversation_id': _convId,
      if (quotedContent != null) 'quote_content': quotedContent,
      if (quotedContent != null) 'quote_sender': quotedSender,
    };

    if (_chatProvider!.isConnected) {
      payload['type'] = 'send_message';
      _chatProvider!.sendWsMessage(payload);
    } else {
      try {
        final r = await ApiClient.post('/chat/send', data: payload);
        if (r.data['success'] == true) {
          setState(() {
            final idx = _msgs.indexWhere((m) => m['id'] == tempId);
            if (idx != -1) _msgs[idx] = {..._msgs[idx], ...r.data['data']};
          });
        }
      } catch (_) {}
    }
  }

  Future<void> _pickMedia(bool isVideo, {bool fromCamera = false}) async {
    final src = fromCamera ? ImageSource.camera : ImageSource.gallery;
    final f = isVideo
        ? await _picker.pickVideo(source: src)
        : await _picker.pickImage(source: src, imageQuality: 75);
    if (f == null) return;
    _uploadMedia(f.path, isVideo ? 'video' : 'image');
  }

  Future<void> _recordVoice() async {
    if (_recorder == null) return;
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      if (mounted) showAppSnackBar(context, 'Microphone permission required', isError: true);
      return;
    }
    final path = '${Directory.systemTemp.path}/rec_${DateTime.now().millisecondsSinceEpoch}.aac';
    try {
      await _recorder!.startRecorder(toFile: path);
      setState(() { _isRecording = true; _recordSecs = 0; });
      if (_convId.isNotEmpty) {
        _chatProvider!.sendWsMessage({'type': 'recording', 'conversation_id': _convId, 'user_id': _myId});
      }
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordSecs++);
      });
    } catch (_) {
      if (mounted) showAppSnackBar(context, 'Recording failed', isError: true);
    }
  }

  Future<void> _stopRecord({bool cancel = false}) async {
    if (_recorder == null) return;
    _recordTimer?.cancel();
    final path = await _recorder!.stopRecorder();
    if (!mounted) return;
    if (_convId.isNotEmpty) {
      _chatProvider!.sendWsMessage({'type': 'stop_recording', 'conversation_id': _convId, 'user_id': _myId});
    }
    setState(() => _isRecording = false);
    if (!cancel && path != null && _recordSecs > 0) _uploadMedia(path, 'audio');
  }

  Future<void> _uploadMedia(String path, String type) async {
    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    setState(() => _msgs.add({
      'id': tempId,
      'sender_id': _myId,
      'content': type,
      'media_url': 'loading',
      'media_type': type,
      'status': 'sent',
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }));
    _scrollToBottom();

    try {
      final r = await ChatService.sendMediaMessage(
          receiverId: widget.userId, filePath: path, mediaType: type);
      if (r['success'] == true) {
        setState(() {
          final idx = _msgs.indexWhere((m) => m['id'] == tempId);
          if (idx != -1) {
            _msgs[idx] = r['data'];
            if (_convId.isEmpty && r['data']['conversation_id'] != null) {
              _convId = r['data']['conversation_id'];
              _chatProvider!.setActiveConversation(_convId);
            }
          }
        });
      } else {
        setState(() => _msgs.removeWhere((m) => m['id'] == tempId));
        if (mounted) showAppSnackBar(context, 'Failed to send $type', isError: true);
      }
    } catch (_) {
      setState(() => _msgs.removeWhere((m) => m['id'] == tempId));
      if (mounted) showAppSnackBar(context, 'Failed to send $type', isError: true);
    }
  }

  void _showMsgOptions(Map<String, dynamic> msg) {
    final isMe = msg['sender_id'] == _myId;
    final isDel = msg['content'] == '__deleted__';
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          Container(width: 36, height: 4,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          if (!isDel) ...[
            ListTile(
              leading: const Icon(Icons.reply, color: AppColors.primary),
              title: const Text('Reply'),
              onTap: () { Navigator.pop(context); setState(() => _quoted = msg); },
            ),
            if (msg['media_url'] == null)
              ListTile(
                leading: const Icon(Icons.copy, color: Colors.blue),
                title: const Text('Copy'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg['content'] ?? ''));
                  Navigator.pop(context);
                  showAppSnackBar(context, 'Copied');
                },
              ),
          ],
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
            title: const Text('Delete for me'),
            onTap: () async {
              final ok = await ConfirmDialog.show(context,
                  title: 'Delete', message: 'Delete for yourself?',
                  confirmText: 'Delete', isDanger: true);
              if (ok == true && mounted) {
                _chatProvider!.sendWsMessage({'type': 'delete_message', 'message_id': msg['id'], 'delete_for_me': true});
                Navigator.pop(context);
              }
            },
          ),
          if (isMe && !isDel)
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete for Everyone',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              onTap: () async {
                final ok = await ConfirmDialog.show(context,
                    title: 'Delete for Everyone', message: 'Delete for everyone?',
                    confirmText: 'Delete', isDanger: true);
                if (ok == true && mounted) {
                  _chatProvider!.sendWsMessage({'type': 'delete_message', 'message_id': msg['id'], 'for_everyone': true});
                  Navigator.pop(context);
                }
              },
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _clearChat() async {
    final ok = await ConfirmDialog.show(context,
        title: 'Clear Chat', message: 'Delete all messages?',
        confirmText: 'Clear', isDanger: true);
    if (ok == true) {
      try {
        await ApiClient.delete('/chat/messages/$_convId/clear');
        setState(() => _msgs.clear());
      } catch (_) {}
    }
  }

  void _reportUser() async {
    final ok = await ConfirmDialog.show(context,
        title: 'Report User', message: 'Report this user?', confirmText: 'Report');
    if (ok == true) {
      try {
        await ApiClient.post('/chat/report?target_user_id=${widget.userId}');
        if (mounted) showAppSnackBar(context, 'Reported');
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _chatProvider?.clearActiveConversation();
    _typingTimer?.cancel();
    _recordTimer?.cancel();
    _recorder?.closeRecorder();
    _wsSub?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  String _statusText(bool isOnline) {
    if (_otherTyping) return 'typing...';
    if (_otherRecording) return 'recording audio...';
    if (isOnline) return 'online';
    if (widget.lastSeen.isNotEmpty) {
      try {
        final dt = DateTime.parse(widget.lastSeen).toUtc().add(const Duration(hours: 5));
        final now = DateTime.now().toUtc().add(const Duration(hours: 5));
        final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
        final mi = dt.minute.toString().padLeft(2, '0');
        final ap = dt.hour < 12 ? 'AM' : 'PM';
        if (now.difference(dt).inDays == 0 && now.day == dt.day)
          return 'last seen today at $h:$mi $ap';
        if (now.difference(dt).inDays < 2)
          return 'last seen yesterday at $h:$mi $ap';
        return 'last seen ${dt.day}/${dt.month}/${dt.year}';
      } catch (_) {}
    }
    return '';
  }

  String _fmtTime(String? s) {
    if (s == null || s.isEmpty) return '';
    try {
      final dt = DateTime.parse(s).toUtc().add(const Duration(hours: 5));
      final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m ${dt.hour < 12 ? 'AM' : 'PM'}';
    } catch (_) { return ''; }
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ChatProvider>();
    final isOnline = cp.isUserOnline(widget.userId);
    final isBlockedByMe = cp.isBlockedByMe(widget.userId);
    final isBlockedByThem = cp.isBlockedByThem(widget.userId);
    final statusTxt = _statusText(isOnline);
    final isActive = statusTxt.contains('online') ||
        statusTxt.contains('typing') || statusTxt.contains('recording');

    return Scaffold(
      backgroundColor: const Color(0xFFECE5DD),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        titleSpacing: 0,
        leadingWidth: 40,
        title: GestureDetector(
          onTap: () => Navigator.pushNamed(context, AppRoutes.userDetail,
              arguments: {'userId': widget.userId, 'name': widget.name}),
          child: Row(children: [
            Stack(children: [
              CircleAvatar(
                radius: 19,
                backgroundImage: widget.photoUrl.isNotEmpty
                    ? NetworkImage(widget.photoUrl.startsWith('http')
                    ? widget.photoUrl
                    : '${AppConstants.baseUrl}/${widget.photoUrl}')
                    : null,
                backgroundColor: Colors.white24,
                child: widget.photoUrl.isEmpty
                    ? const Icon(Icons.person, color: Colors.white, size: 20)
                    : null,
              ),
              if (isOnline)
                Positioned(
                  bottom: 0, right: 0,
                  child: Container(
                    width: 10, height: 10,
                    decoration: BoxDecoration(
                        color: Colors.green, shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5)),
                  ),
                ),
            ]),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.name,
                      style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (statusTxt.isNotEmpty)
                    Row(children: [
                      Text(statusTxt,
                          style: TextStyle(fontSize: 12,
                              color: isActive ? Colors.greenAccent : Colors.white70)),
                      if (isActive) ...[
                        const SizedBox(width: 4),
                        Container(width: 6, height: 6,
                            decoration: const BoxDecoration(
                                color: Colors.greenAccent, shape: BoxShape.circle))
                            .animate(onPlay: (c) => c.repeat(reverse: true))
                            .fade(duration: 700.ms, begin: 0.2, end: 1.0),
                      ]
                    ]),
                ],
              ),
            ),
          ]),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.videocam, color: Colors.white, size: 24),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.videoCall,
                arguments: {'name': widget.name, 'userId': widget.userId}),
          ),
          IconButton(
            icon: const Icon(Icons.call, color: Colors.white, size: 22),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.audioCall,
                arguments: {'name': widget.name, 'userId': widget.userId}),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white, size: 22),
            onSelected: (v) {
              if (v == 'block') cp.blockUser(widget.userId);
              if (v == 'unblock') cp.unblockUser(widget.userId);
              if (v == 'report') _reportUser();
              if (v == 'clear') _clearChat();
              if (v == 'share') Share.share('Check out ${widget.name} on Robina!');
            },
            itemBuilder: (_) => [
              if (!isBlockedByMe)
                const PopupMenuItem(value: 'block', child: Text('Block User')),
              if (isBlockedByMe)
                const PopupMenuItem(value: 'unblock', child: Text('Unblock User')),
              const PopupMenuItem(value: 'report', child: Text('Report User')),
              const PopupMenuItem(value: 'clear', child: Text('Clear Chat')),
              const PopupMenuItem(value: 'share', child: Text('Share Profile')),
            ],
          ),
        ],
      ),
      body: Stack(children: [
        Column(children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                : _msgs.isEmpty
                ? Center(child: Text('No messages yet. Say hi! 👋',
                style: TextStyle(color: Colors.grey[500], fontSize: 14)))
                : ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 80),
              itemCount: _msgs.length,
              itemBuilder: (_, i) => _buildMsg(_msgs[i]),
            ),
          ),
          if (isBlockedByMe)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              color: Colors.red.shade700, width: double.infinity,
              child: const Center(child: Text('You blocked this user.',
                  style: TextStyle(color: Colors.white, fontSize: 13))),
            )
          else if (isBlockedByThem)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              color: Colors.grey.shade700, width: double.infinity,
              child: const Center(child: Text('You cannot message this person.',
                  style: TextStyle(color: Colors.white, fontSize: 13))),
            )
          else
            _buildInputArea(),
        ]),
        if (_showScrollBtn)
          Positioned(
            bottom: 80, right: 16,
            child: FloatingActionButton.small(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primary,
              elevation: 4,
              onPressed: _scrollToBottom,
              child: const Icon(Icons.keyboard_arrow_down),
            ),
          ),
      ]),
    );
  }

  Widget _buildMsg(Map<String, dynamic> m) {
    final isMe = m['sender_id'] == _myId;
    final isDel = m['content'] == '__deleted__';
    final mediaUrl = m['media_url'];
    final isLoadingMedia = mediaUrl == 'loading';
    final hasMedia = mediaUrl != null && !isLoadingMedia;

    return Dismissible(
      key: ValueKey(m['id']),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (_) async { setState(() => _quoted = m); return false; },
      background: const Align(
        alignment: Alignment.centerLeft,
        child: Padding(padding: EdgeInsets.only(left: 12),
            child: Icon(Icons.reply, color: Colors.grey)),
      ),
      child: GestureDetector(
        onLongPress: () => _showMsgOptions(m),
        child: Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
            margin: EdgeInsets.only(bottom: 4, left: isMe ? 60 : 0, right: isMe ? 0 : 60),
            decoration: BoxDecoration(
              color: isMe ? const Color(0xFFDCF8C6) : Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(12),
                topRight: const Radius.circular(12),
                bottomLeft: isMe ? const Radius.circular(12) : const Radius.circular(2),
                bottomRight: isMe ? const Radius.circular(2) : const Radius.circular(12),
              ),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 3, offset: const Offset(0, 1))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Quote
                if (m['quote_content'] != null)
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.05),
                      borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(12), topRight: Radius.circular(12)),
                      border: Border(left: BorderSide(
                          color: isMe ? AppColors.primaryDark : AppColors.primary, width: 3)),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m['quote_sender'] ?? '',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12,
                              color: isMe ? AppColors.primaryDark : AppColors.primary)),
                      Text(m['quote_content'], maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ]),
                  ),

                // Main content
                if (isDel)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: const [
                      Icon(Icons.block, size: 13, color: Colors.grey),
                      SizedBox(width: 4),
                      Text('Message deleted',
                          style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey, fontSize: 13)),
                    ]),
                  )
                else if (isLoadingMedia)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(mainAxisSize: MainAxisSize.min, children: const [
                      SizedBox(width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
                      SizedBox(width: 10),
                      Text('Uploading...', style: TextStyle(fontSize: 13, color: Colors.black54)),
                    ]),
                  )
                else if (hasMedia)
                    _buildMedia(m)
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                      child: Text(m['content'] ?? '',
                          style: const TextStyle(fontSize: 15, color: Colors.black87)),
                    ),

                // Time + tick
                Padding(
                  padding: const EdgeInsets.only(left: 10, right: 8, bottom: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(_fmtTime(m['created_at']),
                          style: const TextStyle(fontSize: 10, color: Colors.black45)),
                      if (isMe) ...[
                        const SizedBox(width: 3),
                        Icon(
                          m['status'] == 'sent' ? Icons.check : Icons.done_all,
                          size: 14,
                          color: m['status'] == 'seen' ? Colors.blue : Colors.black38,
                        ),
                      ]
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMedia(Map<String, dynamic> m) {
    final type = m['media_type'];
    final url = m['media_url'];

    if (type == 'image') {
      return GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(backgroundColor: Colors.black,
                iconTheme: const IconThemeData(color: Colors.white)),
            body: Center(
              child: PhotoView(
                imageProvider: NetworkImage(url),
                backgroundDecoration: const BoxDecoration(color: Colors.black),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 3,
              ),
            ),
          ),
        )),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12), topRight: Radius.circular(12)),
          child: Image.network(
            url,
            width: double.infinity,
            height: 200,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Padding(
              padding: EdgeInsets.all(16),
              child: Icon(Icons.broken_image, size: 48, color: Colors.grey),
            ),
          ),
        ),
      );
    }

    if (type == 'video') {
      return _VideoMsgWidget(url: url);
    }

    if (type == 'audio') {
      return _AudioMsgWidget(url: url, isMe: m['sender_id'] == _myId);
    }

    return const SizedBox.shrink();
  }

  Widget _buildInputArea() {
    return Container(
      color: const Color(0xFFECE5DD),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_quoted != null)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: const Border(left: BorderSide(color: AppColors.primary, width: 3)),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_quoted!['sender_id'] == _myId ? 'You' : widget.name,
                      style: const TextStyle(color: AppColors.primary,
                          fontWeight: FontWeight.bold, fontSize: 12)),
                  Text(_quoted!['content'] ?? '', maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Colors.black54)),
                ]),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.grey, size: 18),
                padding: EdgeInsets.zero,
                onPressed: () => setState(() => _quoted = null),
              ),
            ]),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 3)],
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const SizedBox(width: 12),
                Expanded(
                  child: _isRecording
                      ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Row(children: [
                      const Icon(Icons.mic, color: Colors.red, size: 18)
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .fade(duration: 600.ms, begin: 0.3, end: 1.0),
                      const SizedBox(width: 6),
                      Text('${_recordSecs}s  •  Slide ↑ cancel',
                          style: const TextStyle(color: Colors.red, fontSize: 13)),
                    ]),
                  )
                      : TextField(
                    controller: _msgCtrl,
                    onChanged: _onType,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(fontSize: 15, color: Colors.black87),
                    decoration: const InputDecoration(
                      hintText: 'Message',
                      hintStyle: TextStyle(color: Colors.black38, fontSize: 15),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                if (!_isRecording && _msgCtrl.text.isEmpty) ...[
                  IconButton(
                    icon: const Icon(Icons.attach_file, color: Colors.grey, size: 22),
                    padding: const EdgeInsets.only(bottom: 8),
                    onPressed: _showAttachSheet,
                  ),
                  IconButton(
                    icon: const Icon(Icons.camera_alt, color: Colors.grey, size: 22),
                    padding: const EdgeInsets.only(bottom: 8),
                    onPressed: () => _pickMedia(false, fromCamera: true),
                  ),
                ],
              ]),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: _msgCtrl.text.trim().isNotEmpty ? _send : _isRecording ? _stopRecord : null,
            onLongPress: _msgCtrl.text.trim().isEmpty && !_isRecording ? _recordVoice : null,
            onLongPressUp: _msgCtrl.text.trim().isEmpty && _isRecording ? _stopRecord : null,
            onVerticalDragUpdate: _isRecording
                ? (d) { if ((d.primaryDelta ?? 0) < -10) _stopRecord(cancel: true); }
                : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 46, height: 46,
              margin: const EdgeInsets.only(bottom: 2),
              decoration: BoxDecoration(
                color: _isRecording ? Colors.red : AppColors.primary,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.3),
                    blurRadius: 6, offset: const Offset(0, 2))],
              ),
              child: Icon(
                _msgCtrl.text.isNotEmpty ? Icons.send : (_isRecording ? Icons.stop : Icons.mic),
                color: Colors.white, size: 22,
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  void _showAttachSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 36, height: 4,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _AttachBtn(Icons.image, Colors.purple, 'Gallery', () { Navigator.pop(context); _pickMedia(false); }),
            _AttachBtn(Icons.camera_alt, Colors.pink, 'Camera', () { Navigator.pop(context); _pickMedia(false, fromCamera: true); }),
            _AttachBtn(Icons.videocam, Colors.orange, 'Video', () { Navigator.pop(context); _pickMedia(true); }),
          ]),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

// ── Audio Player Widget ──────────────────────────────────────
class _AudioMsgWidget extends StatefulWidget {
  final String url;
  final bool isMe;
  const _AudioMsgWidget({required this.url, required this.isMe});

  @override
  State<_AudioMsgWidget> createState() => _AudioMsgWidgetState();
}

class _AudioMsgWidgetState extends State<_AudioMsgWidget> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _playing = s == PlayerState.playing);
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() { _position = Duration.zero; _playing = false; });
    });
    // Pre-load duration
    _player.setSourceUrl(widget.url);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final progress = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    final color = widget.isMe ? AppColors.primaryDark : AppColors.primary;

    return Container(
      width: 240,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
      child: Row(children: [
        GestureDetector(
          onTap: () async {
            if (_playing) {
              await _player.pause();
            } else {
              await _player.play(UrlSource(widget.url));
            }
          },
          child: Container(
            width: 42, height: 42,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(_playing ? Icons.pause : Icons.play_arrow,
                color: Colors.white, size: 24),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                trackHeight: 3,
              ),
              child: Slider(
                value: progress,
                onChanged: (v) async {
                  final pos = Duration(milliseconds: (v * _duration.inMilliseconds).round());
                  await _player.seek(pos);
                },
                activeColor: color,
                inactiveColor: Colors.grey[300],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(_fmt(_position),
                    style: const TextStyle(fontSize: 10, color: Colors.black54)),
                Text(_fmt(_duration),
                    style: const TextStyle(fontSize: 10, color: Colors.black54)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ── Video Player Widget ──────────────────────────────────────
class _VideoMsgWidget extends StatefulWidget {
  final String url;
  const _VideoMsgWidget({required this.url});

  @override
  State<_VideoMsgWidget> createState() => _VideoMsgWidgetState();
}

class _VideoMsgWidgetState extends State<_VideoMsgWidget> {
  late VideoPlayerController _ctrl;
  bool _initialized = false;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (mounted) setState(() => _initialized = true);
      }).catchError((_) {
        if (mounted) setState(() => _initialized = false);
      });
    _ctrl.addListener(() {
      if (mounted && _ctrl.value.isPlaying != _playing) {
        setState(() => _playing = _ctrl.value.isPlaying);
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (!_initialized) return;
        // Full screen mein open karo
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(backgroundColor: Colors.black,
                iconTheme: const IconThemeData(color: Colors.white)),
            body: Center(
              child: AspectRatio(
                aspectRatio: _ctrl.value.aspectRatio,
                child: VideoPlayer(_ctrl),
              ),
            ),
            floatingActionButton: FloatingActionButton(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              onPressed: () {
                _playing ? _ctrl.pause() : _ctrl.play();
              },
              child: Icon(_playing ? Icons.pause : Icons.play_arrow),
            ),
          ),
        ));
      },
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(12), topRight: Radius.circular(12)),
        child: Stack(alignment: Alignment.center, children: [
          _initialized
              ? AspectRatio(
            aspectRatio: _ctrl.value.aspectRatio,
            child: VideoPlayer(_ctrl),
          )
              : Container(
            width: double.infinity, height: 160,
            color: Colors.black12,
            child: const Center(
                child: CircularProgressIndicator(
                    color: AppColors.primary, strokeWidth: 2)),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
            child: const Icon(Icons.play_arrow, color: Colors.white, size: 32),
          ),
        ]),
      ),
    );
  }
}

// ── Helpers ──────────────────────────────────────────────────
class _AttachBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  const _AttachBtn(this.icon, this.color, this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: color.withOpacity(0.12),
          child: Icon(icon, color: color, size: 28),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black87)),
      ]),
    );
  }
}

class CustomPhotoView extends StatelessWidget {
  final String url;
  const CustomPhotoView({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return PhotoView(
      imageProvider: NetworkImage(url),
      backgroundDecoration: const BoxDecoration(color: Colors.black),
    );
  }
}