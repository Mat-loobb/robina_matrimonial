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
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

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
  final String userCode;

  const ChatScreen({
    super.key,
    this.name = '',
    this.userId = '',
    this.conversationId = '',
    this.photoUrl = '',
    this.isBlocked = false,
    this.isOnline = false,
    this.lastSeen = '',
    this.userCode = '',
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
  bool _showEmoji = false;
  final FocusNode _focusNode = FocusNode();

  void _markMyMsgsSeen() {
    setState(() {
      _msgs = _msgs.map((m) {
        if (m['sender_id'] == _myId) {
          return Map<String, dynamic>.from(m)..['status'] = 'seen';
        }
        return m;
      }).toList();
    });
  }

  void _markTheirMsgsSeen() {
    setState(() {
      _msgs = _msgs.map((m) {
        if (m['sender_id'] != _myId) {
          return Map<String, dynamic>.from(m)..['status'] = 'seen';
        }
        return m;
      }).toList();
    });
  }

  @override
  void initState() {
    super.initState();
    _convId = widget.conversationId;
    _init();
    _scrollCtrl.addListener(() {
      if (!_scrollCtrl.hasClients) return;
      final nearBottom = _scrollCtrl.position.pixels >=
          _scrollCtrl.position.maxScrollExtent - 150;
      if (!nearBottom && !_showScrollBtn) setState(() => _showScrollBtn = true);
      if (nearBottom && _showScrollBtn) setState(() => _showScrollBtn = false);
    });
  }

  Future<void> _init() async {
    _myId = await StorageService.getUserId() ?? '';
    _recorder = FlutterSoundRecorder();
    try {
      await _recorder!.openRecorder();
    } catch (_) {}
    if (!mounted) return;

    _chatProvider = context.read<ChatProvider>();
    if (_convId.isNotEmpty) {
      _chatProvider!.setActiveConversation(_convId);
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted && _convId.isNotEmpty) {
          _chatProvider!.sendWsMessage({
            'type': 'set_active_conversation',
            'conversation_id': _convId,
          });
        }
      });
    }

    _wsSub = _chatProvider!.wsEvents.listen((msg) {
      if (!mounted) return;
      final type = msg['type'];
      final cId = msg['conversation_id']?.toString();

      final isRelevant = cId == _convId ||
          (_convId.isEmpty && msg['sender_id'] == widget.userId);

      if (type == 'new_message' && isRelevant) {
        if (_convId.isEmpty && cId != null) {
          _convId = cId;
          _chatProvider!.setActiveConversation(_convId);
        }
        setState(() {
          final tempIdx = _msgs.indexWhere((m) =>
          m['id'].toString().startsWith('temp_') &&
              m['content'] == msg['content'] &&
              m['sender_id'] == msg['sender_id']);
          if (tempIdx != -1) {
            final existing = _msgs[tempIdx];
            // ✅ FIX: status properly set karo — delivered/seen/sent
            _msgs[tempIdx] = {
              ...existing,
              ...msg,
              'media_url': msg['media_url'] ?? existing['media_url'],
              'media_type': msg['media_type'] ?? existing['media_type'],
              'status': msg['status'] ?? existing['status'] ?? 'sent',
            };
          } else {
            _msgs.add(msg);
          }
        });
        if (msg['sender_id'] != _myId) {
          _chatProvider!.sendWsMessage(
              {'type': 'messages_seen', 'conversation_id': _convId});
          _markTheirMsgsSeen();
        }
        if (msg['sender_id'] == _myId && msg['status'] == 'seen') {
          _markMyMsgsSeen();
        }
        _scrollToBottom();
      } else if (type == 'messages_seen' && cId == _convId) {
        _markMyMsgsSeen();
      } else if (type == 'message_deleted' && msg['for_everyone'] == true) {
        setState(() {
          _msgs = _msgs.map((m) {
            if (m['id'] == msg['message_id']) {
              return Map<String, dynamic>.from(m)..['content'] = '__deleted__';
            }
            return m;
          }).toList();
        });
      } else if (type == 'message_deleted_for_me') {
        setState(() =>
            _msgs.removeWhere((m) => m['id'] == msg['message_id']));
      } else if (type == 'user_online' || type == 'user_offline') {
        setState(() {});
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
        try {
          await ApiClient.post('/chat/conversations/$_convId/read');
        } catch (_) {}
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToBottom();
        });
      } catch (_) {
        if (mounted) setState(() => _isLoading = false);
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _scrollToBottom() {
    if (!mounted) return;
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      }
    });
  }

  void _onType(String text) {
    final payload = {
      'type': text.isNotEmpty ? 'typing' : 'stop_typing',
      'conversation_id': _convId,
      'receiver_id': widget.userId,
      'user_id': _myId,
    };
    if (text.isNotEmpty && !_isTyping) {
      setState(() => _isTyping = true);
      _chatProvider!.sendWsMessage(payload);
    } else if (text.isEmpty && _isTyping) {
      setState(() => _isTyping = false);
      _chatProvider!.sendWsMessage(payload);
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 3), () {
      if (_isTyping && mounted) {
        setState(() => _isTyping = false);
        _chatProvider!.sendWsMessage({...payload, 'type': 'stop_typing'});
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
        'status': 'sending',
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
          final resData = r.data['data'];
          setState(() {
            final idx = _msgs.indexWhere((m) => m['id'] == tempId);
            if (idx != -1)
              _msgs[idx] = {..._msgs[idx], ...resData, 'status': 'sent'};
            if (_convId.isEmpty && resData['conversation_id'] != null) {
              _convId = resData['conversation_id'].toString();
              _chatProvider!.setActiveConversation(_convId);
            }
          });
        }
      } catch (_) {
        setState(() {
          final idx = _msgs.indexWhere((m) => m['id'] == tempId);
          if (idx != -1) _msgs[idx]['status'] = 'error';
        });
      }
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
    if (!status.isGranted) return;
    final path =
        '${Directory.systemTemp.path}/rec_${DateTime.now().millisecondsSinceEpoch}.aac';
    try {
      await _recorder!.startRecorder(toFile: path);
      setState(() { _isRecording = true; _recordSecs = 0; });
      _chatProvider!.sendWsMessage({
        'type': 'recording',
        'conversation_id': _convId,
        'receiver_id': widget.userId,
        'user_id': _myId
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordSecs++);
      });
    } catch (_) {}
  }

  Future<void> _stopRecord({bool cancel = false}) async {
    if (_recorder == null) return;
    _recordTimer?.cancel();
    final path = await _recorder!.stopRecorder();
    if (!mounted) return;
    _chatProvider!.sendWsMessage({
      'type': 'stop_recording',
      'conversation_id': _convId,
      'receiver_id': widget.userId,
      'user_id': _myId
    });
    setState(() => _isRecording = false);
    if (!cancel && path != null && _recordSecs > 0) _uploadMedia(path, 'audio');
  }

  Future<void> _uploadMedia(String path, String type) async {
    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    setState(() => _msgs.add({
      'id': tempId,
      'sender_id': _myId,
      'content': type == 'audio' ? '🎤 Voice' : type == 'video' ? '🎥 Video' : '📷 Photo',
      'media_url': 'uploading',
      'media_type': type,
      'local_path': path,
      'status': 'sending',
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
            _msgs[idx] = {
              ..._msgs[idx],
              ...r['data'],
              'status': r['data']['status'] ?? 'sent',
              'local_path': null,
            };
            if (_convId.isEmpty && r['data']['conversation_id'] != null) {
              _convId = r['data']['conversation_id'].toString();
              _chatProvider!.setActiveConversation(_convId);
            }
          }
        });
      } else {
        setState(() {
          final idx = _msgs.indexWhere((m) => m['id'] == tempId);
          if (idx != -1) { _msgs[idx]['status'] = 'error'; _msgs[idx]['media_url'] = null; }
        });
      }
    } catch (_) {
      setState(() {
        final idx = _msgs.indexWhere((m) => m['id'] == tempId);
        if (idx != -1) { _msgs[idx]['status'] = 'error'; _msgs[idx]['media_url'] = null; }
      });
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
              Navigator.pop(context);
              final ok = await ConfirmDialog.show(context,
                  title: 'Delete Message',
                  message: 'Delete this message for yourself?',
                  confirmText: 'Delete', isDanger: true);
              if (ok == true && mounted) {
                _chatProvider!.sendWsMessage({
                  'type': 'delete_message', 'message_id': msg['id'], 'delete_for_me': true
                });
              }
            },
          ),
          if (isMe && !isDel)
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete for Everyone',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              onTap: () async {
                Navigator.pop(context);
                final ok = await ConfirmDialog.show(context,
                    title: 'Delete for Everyone',
                    message: 'Delete this message for everyone?',
                    confirmText: 'Delete', isDanger: true);
                if (ok == true && mounted) {
                  _chatProvider!.sendWsMessage({
                    'type': 'delete_message', 'message_id': msg['id'], 'for_everyone': true
                  });
                }
              },
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  void dispose() {
    _chatProvider?.clearActiveConversation();
    if (_isTyping && _convId.isNotEmpty) {
      _chatProvider?.sendWsMessage({
        'type': 'stop_typing', 'conversation_id': _convId,
        'receiver_id': widget.userId, 'user_id': _myId
      });
    }
    _typingTimer?.cancel();
    _recordTimer?.cancel();
    _recorder?.closeRecorder();
    _wsSub?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _statusText(bool isOnline, String realTimeStatus, String lastSeen) {
    if (realTimeStatus == 'typing') return 'typing...';
    if (realTimeStatus == 'recording') return 'recording audio...';
    if (isOnline) return 'online';
    if (lastSeen.isNotEmpty) {
      try {
        final dt = DateTime.parse(
            lastSeen.endsWith('Z') ? lastSeen : '${lastSeen}Z')
            .toLocal();
        final now = DateTime.now();
        final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
        final mi = dt.minute.toString().padLeft(2, '0');
        final ap = dt.hour < 12 ? 'AM' : 'PM';
        final diff = DateTime(now.year, now.month, now.day)
            .difference(DateTime(dt.year, dt.month, dt.day))
            .inDays;
        if (diff == 0) return 'last seen today at $h:$mi $ap';
        if (diff == 1) return 'last seen yesterday at $h:$mi $ap';
        return 'last seen ${dt.day}/${dt.month}/${dt.year}';
      } catch (_) {}
    }
    return '';
  }

  String _fmtTime(String? s) {
    if (s == null || s.isEmpty) return '';
    try {
      final dt = DateTime.parse(s.endsWith('Z') ? s : '${s}Z').toLocal();
      final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m ${dt.hour < 12 ? 'AM' : 'PM'}';
    } catch (_) { return ''; }
  }

  String _getDateDivider(String dateStr) {
    try {
      final dt = DateTime.parse(
          dateStr.endsWith('Z') ? dateStr : '${dateStr}Z')
          .toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final msgDate = DateTime(dt.year, dt.month, dt.day);
      final diff = today.difference(msgDate).inDays;
      if (diff == 0) return 'Today';
      if (diff == 1) return 'Yesterday';
      if (diff < 7) return DateFormat('EEEE').format(dt);
      return DateFormat('dd MMMM yyyy').format(dt);
    } catch (_) { return ''; }
  }

  void _toggleEmoji() {
    if (_showEmoji) { _focusNode.requestFocus(); } else { _focusNode.unfocus(); }
    setState(() => _showEmoji = !_showEmoji);
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ChatProvider>();
    final isOnline = cp.isUserOnline(widget.userId);
    final realTimeStatus = cp.getUserStatus(widget.userId);
    final isBlockedByMe = cp.isBlockedByMe(widget.userId);
    final isBlockedByThem = cp.isBlockedByThem(widget.userId);

    final cpLastSeen = cp.getUserLastSeen(widget.userId);
    final effectiveLastSeen = cpLastSeen.isNotEmpty ? cpLastSeen : widget.lastSeen;
    final cpPhoto = cp.getUserPhoto(widget.userId);
    final effectivePhoto = cpPhoto.isNotEmpty ? cpPhoto : widget.photoUrl;

    final statusTxt = _statusText(isOnline, realTimeStatus, effectiveLastSeen);
    final isActive = statusTxt.contains('online') ||
        statusTxt.contains('typing') ||
        statusTxt.contains('recording');

    return PopScope(
      canPop: !_showEmoji,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_showEmoji) setState(() => _showEmoji = false);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          titleSpacing: 0,
          leadingWidth: 40,
          title: GestureDetector(
            onTap: () => Navigator.pushNamed(context, AppRoutes.userDetail,
                arguments: {'userId': widget.userId, 'name': widget.name}),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: Colors.white24,
                  backgroundImage: effectivePhoto.isNotEmpty
                      ? NetworkImage(effectivePhoto)
                      : null,
                  child: effectivePhoto.isEmpty
                      ? const Icon(Icons.person, color: Colors.white, size: 20)
                      : null,
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(widget.name,
                        style: const TextStyle(
                            fontSize: 16,
                            color: Colors.white,
                            fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    if (statusTxt.isNotEmpty)
                      Row(children: [
                        Text(statusTxt,
                            style: TextStyle(
                                fontSize: 12,
                                color: isActive
                                    ? Colors.greenAccent
                                    : Colors.white70)),
                        if (isActive) ...[
                          const SizedBox(width: 4),
                          Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                  color: Colors.greenAccent,
                                  shape: BoxShape.circle))
                              .animate(onPlay: (c) => c.repeat(reverse: true))
                              .fade(duration: 700.ms, begin: 0.2, end: 1.0),
                        ]
                      ])
                    else if (widget.userCode.isNotEmpty)
                      Text(widget.userCode,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white60)),
                  ],
                ),
              ],
            ),
          ),
          centerTitle: true,
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: Colors.white, size: 22),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              color: Colors.white,
              surfaceTintColor: Colors.white,
              elevation: 4,
              offset: const Offset(0, 45),
              onSelected: (v) {
                if (v == 'block') cp.blockUser(widget.userId);
                if (v == 'unblock') cp.unblockUser(widget.userId);
                if (v == 'report') Navigator.pop(context);
              },
              itemBuilder: (_) => [
                if (!isBlockedByMe)
                  PopupMenuItem(
                    value: 'block',
                    child: Row(children: [
                      const Icon(Icons.block, color: Colors.redAccent, size: 18),
                      const SizedBox(width: 8),
                      const Text('Block User', style: TextStyle(fontSize: 14)),
                    ]),
                  ),
                if (isBlockedByMe)
                  PopupMenuItem(
                    value: 'unblock',
                    child: Row(children: [
                      const Icon(Icons.check_circle_outline,
                          color: AppColors.primary, size: 18),
                      const SizedBox(width: 8),
                      const Text('Unblock User', style: TextStyle(fontSize: 14)),
                    ]),
                  ),
                const PopupMenuItem(
                  value: 'report',
                  child: Row(children: [
                    Icon(Icons.report_gmailerrorred, color: Colors.orange, size: 18),
                    SizedBox(width: 8),
                    Text('Report User', style: TextStyle(fontSize: 14)),
                  ]),
                ),
              ],
            ),
          ],
        ),
        body: SafeArea(
          bottom: true,
          child: Stack(children: [
            Column(children: [
              Expanded(
                child: _isLoading
                    ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary))
                    : ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                  itemCount: _msgs.length,
                  itemBuilder: (_, i) {
                    final m = _msgs[i];
                    bool showDate = i == 0;
                    if (!showDate) {
                      final prevDate =
                      _getDateDivider(_msgs[i - 1]['created_at']);
                      final currDate = _getDateDivider(m['created_at']);
                      if (prevDate != currDate) showDate = true;
                    }
                    return Column(children: [
                      if (showDate)
                        Container(
                          margin:
                          const EdgeInsets.symmetric(vertical: 16),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(8)),
                          child: Text(_getDateDivider(m['created_at']),
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black54)),
                        ),
                      _buildMsg(m),
                    ]);
                  },
                ),
              ),
              if (isBlockedByMe)
                Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    color: Colors.red.shade700,
                    width: double.infinity,
                    child: const Center(
                        child: Text('You blocked this user.',
                            style: TextStyle(
                                color: Colors.white, fontSize: 13))))
              else if (isBlockedByThem)
                Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    color: Colors.grey.shade700,
                    width: double.infinity,
                    child: const Center(
                        child: Text('You cannot message this person.',
                            style: TextStyle(
                                color: Colors.white, fontSize: 13))))
              else
                _buildInputArea(),
              if (_showEmoji) _buildEmojiPicker(),
            ]),
            if (_showScrollBtn)
              Positioned(
                  bottom: _showEmoji ? 268 : 72,
                  right: 16,
                  child: FloatingActionButton.small(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primary,
                      elevation: 4,
                      onPressed: _scrollToBottom,
                      child: const Icon(Icons.keyboard_arrow_down))),
          ]),
        ),
      ),
    );
  }

  Widget _buildMsg(Map<String, dynamic> m) {
    final isMe = m['sender_id'] == _myId;
    final isDel = m['content'] == '__deleted__';
    final mediaUrl = m['media_url'];
    final localPath = m['local_path'];
    final isUploading = mediaUrl == 'uploading' || mediaUrl == 'loading';
    final hasMedia = mediaUrl != null && !isUploading;
    final status = m['status'] ?? 'sent';

    final bgColor = isMe ? AppColors.primary : const Color(0xFFF0F0F0);
    final textColor = isMe ? Colors.white : Colors.black87;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
            bottom: 6, left: isMe ? 60 : 0, right: isMe ? 0 : 60),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft:
            isMe ? const Radius.circular(12) : const Radius.circular(2),
            bottomRight:
            isMe ? const Radius.circular(2) : const Radius.circular(12),
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 3,
                offset: const Offset(0, 1))
          ],
        ),
        child: InkWell(
          onLongPress: () => _showMsgOptions(m),
          borderRadius: BorderRadius.circular(12),
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (m['quote_content'] != null)
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.1),
                      borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(12),
                          topRight: Radius.circular(12)),
                      border: Border(
                          left: BorderSide(
                              color: isMe ? Colors.white54 : AppColors.primary,
                              width: 3)),
                    ),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m['quote_sender'] ?? '',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: isMe
                                      ? Colors.white70
                                      : AppColors.primary)),
                          Text(m['quote_content'],
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: isMe
                                      ? Colors.white60
                                      : Colors.black54)),
                        ]),
                  ),
                if (isDel)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.block,
                          size: 13,
                          color: isMe ? Colors.white60 : Colors.grey),
                      const SizedBox(width: 4),
                      Text('Message deleted',
                          style: TextStyle(
                              fontStyle: FontStyle.italic,
                              color: isMe ? Colors.white60 : Colors.grey,
                              fontSize: 13)),
                    ]),
                  )
                else if (isUploading)
                  _buildUploadingWidget(m, localPath, isMe)
                else if (hasMedia)
                    _buildMedia(m, isMe)
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
                      child: Text(m['content'] ?? '',
                          style: TextStyle(fontSize: 15, color: textColor)),
                    ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 8, 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (status == 'error')
                        const Icon(Icons.error_outline,
                            size: 12, color: Colors.red),
                      const SizedBox(width: 12),
                      Text(_fmtTime(m['created_at']),
                          style: TextStyle(
                              fontSize: 10,
                              color:
                              isMe ? Colors.white70 : Colors.black45)),
                      if (isMe && status != 'error') ...[
                        const SizedBox(width: 3),
                        _buildTick(status, isMe),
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

  Widget _buildTick(String status, bool isMe) {
    final color = isMe ? Colors.white70 : Colors.black38;
    final blueColor = isMe ? Colors.white : Colors.blue;
    if (status == 'sending')
      return Icon(Icons.access_time, size: 13, color: color);
    if (status == 'sent') return Icon(Icons.check, size: 14, color: color);
    if (status == 'delivered')
      return Icon(Icons.done_all, size: 14, color: color);
    if (status == 'seen')
      return Icon(Icons.done_all, size: 14, color: blueColor);
    return const SizedBox.shrink();
  }

  Widget _buildUploadingWidget(
      Map<String, dynamic> m, String? localPath, bool isMe) {
    final type = m['media_type'] ?? '';
    return Container(
      width: 200,
      padding: const EdgeInsets.all(12),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
              color: isMe
                  ? Colors.white24
                  : AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle),
          child: Center(
              child: Icon(
                  type == 'audio'
                      ? Icons.mic
                      : type == 'video'
                      ? Icons.videocam
                      : Icons.image,
                  color: isMe ? Colors.white : AppColors.primary,
                  size: 22)),
        ),
        const SizedBox(width: 10),
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      type == 'audio'
                          ? 'Voice Note'
                          : type == 'video'
                          ? 'Video'
                          : 'Photo',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isMe ? Colors.white : Colors.black87)),
                  const SizedBox(height: 4),
                  Row(children: [
                    SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: isMe
                                ? Colors.white70
                                : AppColors.primary.withValues(alpha: 0.7))),
                    const SizedBox(width: 6),
                    Text('Uploading...',
                        style: TextStyle(
                            fontSize: 11,
                            color: isMe ? Colors.white60 : Colors.grey[500])),
                  ]),
                ])),
      ]),
    );
  }

  Widget _buildMedia(Map<String, dynamic> m, bool isMe) {
    final type = m['media_type'];
    final url = m['media_url'];
    if (type == 'image') {
      return GestureDetector(
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => Scaffold(
                    backgroundColor: Colors.black,
                    appBar: AppBar(
                        backgroundColor: Colors.black,
                        iconTheme:
                        const IconThemeData(color: Colors.white)),
                    body: Center(
                        child: PhotoView(
                            imageProvider:
                            CachedNetworkImageProvider(url),
                            backgroundDecoration:
                            const BoxDecoration(color: Colors.black),
                            minScale: PhotoViewComputedScale.contained,
                            maxScale:
                            PhotoViewComputedScale.covered * 3))))),
        child: AppNetworkImage(
            url: url,
            width: 250,
            height: 200,
            borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12)),
            errorWidget: const Padding(
                padding: EdgeInsets.all(16),
                child: Icon(Icons.broken_image,
                    size: 48, color: Colors.grey))),
      );
    }
    if (type == 'video') return _VideoMsgWidget(url: url);
    if (type == 'audio') return _AudioMsgWidget(url: url, isMe: isMe);
    return const SizedBox.shrink();
  }

  Widget _buildInputArea() {
    final hasText = _msgCtrl.text.trim().isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_quoted != null)
          Container(
            margin: const EdgeInsets.only(bottom: 6, left: 8, right: 60),
            padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 4)
                ],
                border: const Border(
                    left: BorderSide(color: AppColors.primary, width: 4))),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            _quoted!['sender_id'] == _myId
                                ? 'You'
                                : widget.name,
                            style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12)),
                        Text(_quoted!['content'] ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, color: Colors.black54))
                      ])),
              GestureDetector(
                  onTap: () => setState(() => _quoted = null),
                  child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.close,
                          color: Colors.grey, size: 18))),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(
                        color: AppColors.primary, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 4,
                          offset: const Offset(0, 1))
                    ]),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton(
                        onPressed: _toggleEmoji,
                        icon: Icon(
                            _showEmoji
                                ? Icons.keyboard_rounded
                                : Icons.emoji_emotions_outlined,
                            color: Colors.grey[600],
                            size: 24),
                        padding: const EdgeInsets.only(bottom: 2),
                      ),
                      Expanded(
                        child: _isRecording
                            ? Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 12, horizontal: 4),
                            child: Row(children: [
                              const Icon(Icons.mic,
                                  color: Colors.red, size: 18)
                                  .animate(
                                  onPlay: (c) =>
                                      c.repeat(reverse: true))
                                  .fade(
                                  duration: 600.ms,
                                  begin: 0.3,
                                  end: 1.0),
                              const SizedBox(width: 6),
                              Text(
                                  '${_recordSecs}s  •  Slide ↑ cancel',
                                  style: const TextStyle(
                                      color: Colors.red,
                                      fontSize: 14))
                            ]))
                            : TextField(
                          controller: _msgCtrl,
                          focusNode: _focusNode,
                          onTap: () {
                            if (_showEmoji)
                              setState(() => _showEmoji = false);
                          },
                          onChanged: _onType,
                          minLines: 1,
                          maxLines: 5,
                          textCapitalization:
                          TextCapitalization.sentences,
                          style: const TextStyle(
                              fontSize: 16, color: Colors.black87),
                          decoration: const InputDecoration(
                            hintText: 'Message',
                            hintStyle: TextStyle(
                                color: Color(0xFF9E9E9E),
                                fontSize: 16),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                                vertical: 10, horizontal: 4),
                            isDense: true,
                          ),
                        ),
                      ),
                      if (!_isRecording) ...[
                        GestureDetector(
                          onTap: _showAttachSheet,
                          child: Padding(
                            padding: const EdgeInsets.only(
                                bottom: 10, right: 12),
                            child: Transform.rotate(
                                angle: 0.6,
                                child: Icon(Icons.attach_file,
                                    color: Colors.grey[600], size: 22)),
                          ),
                        ),
                        if (!hasText)
                          GestureDetector(
                            onTap: () =>
                                _pickMedia(false, fromCamera: true),
                            child: Padding(
                              padding: const EdgeInsets.only(
                                  bottom: 10, right: 12),
                              child: Icon(Icons.camera_alt,
                                  color: Colors.grey[600], size: 22),
                            ),
                          ),
                      ],
                      if (!_isRecording && hasText)
                        const SizedBox(width: 8),
                    ]),
              ),
            ),
            const SizedBox(width: 5),
            GestureDetector(
              onTap: hasText ? _send : _isRecording ? _stopRecord : null,
              onLongPress:
              !hasText && !_isRecording ? _recordVoice : null,
              onLongPressUp:
              !hasText && _isRecording ? _stopRecord : null,
              onVerticalDragUpdate: _isRecording
                  ? (d) {
                if ((d.primaryDelta ?? 0) < -10)
                  _stopRecord(cancel: true);
              }
                  : null,
              child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                      color: _isRecording ? Colors.red : AppColors.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color:
                            Colors.black.withValues(alpha: 0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2))
                      ]),
                  child: Icon(
                      hasText
                          ? Icons.send
                          : (_isRecording ? Icons.stop : Icons.mic),
                      color: Colors.white,
                      size: 22)),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _buildEmojiPicker() {
    final List<String> emojis = [
      '😀','😃','😄','😁','😆','😅','😂','🤣','😊','😇','🙂','🙃','😉','😌',
      '😍','🥰','😘','😗','😙','😚','😋','😛','😝','😜','🤪','🤨','🧐','🤓',
      '😎','🤩','🥳','😏','😒','😞','😔','😟','😕','🙁','☹️','😣','😖','😫',
      '😩','🥺','😢','😭','😤','😠','😡','🤬','🤯','😳','🥵','🥶','😱','😨',
      '😰','😥','😓','🤗','🤔','🤭','🤫','🤥','😶','😐','😑','😬','🙄','😯',
      '😦','😧','😮','😲','🥱','😴','🤤','😪','😵','🤐','🥴','🤢','🤮','🤧',
      '😷','🤒','🤕','🤑','🤠','😈','👿','👹','👺','🤡','💩','👻','💀','☠️',
      '👽','👾','🤖','🎃','😺','😸','😹','😻','😼','😽','🙀','😿','😾',
      '🙌','👏','👋','👍','👊','✊','🤛','🤜','🤞','✌️','🤟','🤘','👌',
      '👈','👉','👆','👇','✋','🤚','🖐','🖖','🤙','💪','🦾','✍️','🙏',
    ];
    return Container(
      height: 260,
      color: Colors.white,
      child: Column(children: [
        Expanded(
          child: GridView.builder(
            padding:
            const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8),
            itemCount: emojis.length,
            itemBuilder: (context, index) => GestureDetector(
              onTap: () {
                final text = _msgCtrl.text;
                final selection = _msgCtrl.selection;
                final emoji = emojis[index];
                if (selection.baseOffset >= 0) {
                  final newText = text.replaceRange(
                      selection.start, selection.end, emoji);
                  _msgCtrl.text = newText;
                  _msgCtrl.selection = TextSelection.collapsed(
                      offset: selection.start + emoji.length);
                } else {
                  _msgCtrl.text += emoji;
                }
                _onType(_msgCtrl.text);
              },
              child: Center(
                  child: Text(emojis[index],
                      style: const TextStyle(fontSize: 26))),
            ),
          ),
        ),
        Container(
          padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          color: Colors.grey[100],
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            IconButton(
              icon: const Icon(Icons.backspace_outlined,
                  color: Colors.grey),
              onPressed: () {
                final text = _msgCtrl.text;
                if (text.isNotEmpty) {
                  _msgCtrl.text =
                      text.characters.skipLast(1).toString();
                  _onType(_msgCtrl.text);
                }
              },
            ),
          ]),
        )
      ]),
    );
  }

  void _showAttachSheet() {
    showModalBottomSheet(
        context: context,
        shape: const RoundedRectangleBorder(
            borderRadius:
            BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 20),
              Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _AttachBtn(Icons.image, Colors.purple, 'Gallery', () {
                      Navigator.pop(context);
                      _pickMedia(false);
                    }),
                    _AttachBtn(Icons.camera_alt, Colors.pink, 'Camera',
                            () {
                          Navigator.pop(context);
                          _pickMedia(false, fromCamera: true);
                        }),
                    _AttachBtn(Icons.videocam, Colors.orange, 'Video', () {
                      Navigator.pop(context);
                      _pickMedia(true);
                    }),
                  ]),
              const SizedBox(height: 8)
            ])));
  }
}

class _AudioMsgWidget extends StatefulWidget {
  final String url;
  final bool isMe;
  const _AudioMsgWidget({required this.url, required this.isMe});
  @override
  State<_AudioMsgWidget> createState() => _AudioMsgWidgetState();
}

class _AudioMsgWidgetState extends State<_AudioMsgWidget> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false, _loading = false;
  Duration _duration = Duration.zero, _position = Duration.zero;
  StreamSubscription? _durSub, _posSub, _stateSub, _completeSub;

  @override
  void initState() {
    super.initState();
    _loadDuration();
    _durSub = _player.onDurationChanged
        .listen((d) { if (mounted) setState(() => _duration = d); });
    _posSub = _player.onPositionChanged
        .listen((p) { if (mounted) setState(() => _position = p); });
    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() {
        _playing = s == PlayerState.playing;
        if (s == PlayerState.playing) _loading = false;
      });
    });
    _completeSub = _player.onPlayerComplete.listen((_) {
      if (mounted)
        setState(() { _position = Duration.zero; _playing = false; });
    });
  }

  Future<void> _loadDuration() async {
    try { await _player.setSource(UrlSource(widget.url)); } catch (_) {}
  }

  @override
  void dispose() {
    _durSub?.cancel(); _posSub?.cancel();
    _stateSub?.cancel(); _completeSub?.cancel();
    _player.stop(); _player.dispose();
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
        ? (_position.inMilliseconds / _duration.inMilliseconds)
        .clamp(0.0, 1.0)
        : 0.0;
    final color = widget.isMe ? Colors.white : AppColors.primary;
    final trackColor = widget.isMe ? Colors.white30 : Colors.grey[300];

    return Container(
      width: 240,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(children: [
        GestureDetector(
          onTap: () async {
            if (_playing) {
              await _player.pause();
            } else {
              if (mounted) setState(() => _loading = true);
              await _player.play(UrlSource(widget.url));
            }
          },
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
                color: widget.isMe
                    ? Colors.white24
                    : AppColors.primary.withValues(alpha: 0.15),
                shape: BoxShape.circle),
            child: _loading
                ? Padding(
                padding: const EdgeInsets.all(9),
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: color))
                : Icon(_playing ? Icons.pause : Icons.play_arrow,
                color: color, size: 22),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 5),
                    trackHeight: 2,
                    overlayShape:
                    const RoundSliderOverlayShape(overlayRadius: 8),
                  ),
                  child: Slider(
                    value: progress.toDouble(),
                    onChanged: (v) async {
                      final pos = Duration(
                          milliseconds:
                          (v * _duration.inMilliseconds).round());
                      await _player.seek(pos);
                    },
                    activeColor: color,
                    inactiveColor: trackColor,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    _playing || _position.inSeconds > 0
                        ? _fmt(_position)
                        : _fmt(_duration),
                    style: TextStyle(
                        fontSize: 10,
                        color: widget.isMe
                            ? Colors.white70
                            : Colors.black54),
                  ),
                ),
              ]),
        ),
      ]),
    );
  }
}

class _VideoMsgWidget extends StatefulWidget {
  final String url;
  const _VideoMsgWidget({required this.url});
  @override
  State<_VideoMsgWidget> createState() => _VideoMsgWidgetState();
}

class _VideoMsgWidgetState extends State<_VideoMsgWidget> {
  VideoPlayerController? _ctrl;
  bool _initialized = false, _playing = false, _loadingInit = false;
  VoidCallback? _videoListener;

  Future<void> _initAndPlay() async {
    if (_initialized && _ctrl != null) {
      _playing ? _ctrl!.pause() : _ctrl!.play();
      return;
    }
    if (_loadingInit) return;
    if (mounted) setState(() => _loadingInit = true);
    try {
      final ctrl =
      VideoPlayerController.networkUrl(Uri.parse(widget.url));
      await ctrl.initialize();
      _videoListener = () {
        if (mounted && ctrl.value.isPlaying != _playing)
          setState(() => _playing = ctrl.value.isPlaying);
      };
      ctrl.addListener(_videoListener!);
      if (mounted) {
        setState(() {
          _ctrl = ctrl;
          _initialized = true;
          _loadingInit = false;
        });
        ctrl.play();
      } else {
        ctrl.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => _loadingInit = false);
    }
  }

  @override
  void dispose() {
    if (_videoListener != null) _ctrl?.removeListener(_videoListener!);
    _ctrl?.pause();
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
        onTap: _initAndPlay,
        child: ClipRRect(
            borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12)),
            child: Stack(alignment: Alignment.center, children: [
              if (_initialized && _ctrl != null)
                AspectRatio(
                    aspectRatio: _ctrl!.value.aspectRatio,
                    child: VideoPlayer(_ctrl!))
              else
                Container(
                    width: double.infinity,
                    height: 160,
                    color: Colors.black12,
                    child: Center(
                        child: _loadingInit
                            ? const CircularProgressIndicator(
                            color: AppColors.primary, strokeWidth: 2)
                            : const Icon(Icons.video_library,
                            color: Colors.black26, size: 48))),
              if (!_playing)
                Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                        color: Colors.black45, shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow,
                        color: Colors.white, size: 32))
            ])));
  }
}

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
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color, size: 28)),
          const SizedBox(height: 8),
          Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.black87))
        ]));
  }
}