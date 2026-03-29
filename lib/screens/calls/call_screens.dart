import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../theme/app_theme.dart';
import '../../services/api_client.dart';
import '../../services/storage_service.dart';
import '../../utils/api_constants.dart';
import 'package:provider/provider.dart';
import '../home/home_screen.dart';

const String agoraAppId = '8733b70ed503472b96a6ae8107007523';

// ─── AUDIO CALL ───────────────────────────────────────────────────────────────
class AudioCallScreen extends StatefulWidget {
  final String calleeName;
  final String calleeId;   // receiver ka userId — REQUIRED for outgoing
  final String? channelName; // incoming call pe channel aata hai backend se

  const AudioCallScreen({
    super.key,
    this.calleeName = 'User',
    this.calleeId = '',
    this.channelName,
  });

  @override
  State<AudioCallScreen> createState() => _AudioCallScreenState();
}

class _AudioCallScreenState extends State<AudioCallScreen> {
  RtcEngine? _engine;
  bool _isMuted = false;
  bool _isSpeaker = false;
  bool _isConnected = false;
  bool _isInitializing = true;
  bool _isEndingCall = false;
  bool _isOutgoing = true;   // outgoing = true, incoming = false
  String _callStatus = 'Connecting...';
  int _secondsElapsed = 0;
  String _token = '';
  late String _channelName;
  int _myUid = 0;            // backend se milta hai — unique per user
  int _remoteUid = 0;

  @override
  void initState() {
    super.initState();
    // Incoming call pe channelName already aata hai
    _isOutgoing = widget.channelName == null || widget.channelName!.isEmpty;
    _channelName = widget.channelName?.isNotEmpty == true
        ? widget.channelName!
        : 'audio_${widget.calleeId}_${DateTime.now().millisecondsSinceEpoch}';
    _initCall();
  }

  Timer? _connectTimer;

  Future<void> _initCall() async {
    await Permission.microphone.request();
    await _getTokenAndUid();

    if (_isOutgoing && widget.calleeId.isNotEmpty) {
      try {
        final r = await ApiClient.get('/users/${widget.calleeId}/status');
        final isOnline = r.data['is_online'] == true;
        if (mounted) setState(() => _callStatus = isOnline ? 'Ringing...' : 'Calling...');
      } catch (_) {}
    }
    
    _connectTimer = Timer(const Duration(seconds: 60), () {
      if (mounted && !_isConnected) {
        setState(() => _callStatus = 'No Answer');
        Future.delayed(const Duration(seconds: 2), _endCall);
      }
    });

    await _initAgora();
    // Sirf outgoing call pe notify karo
    if (_isOutgoing && widget.calleeId.isNotEmpty) {
      await _notifyReceiver();
    }
  }

  Future<void> _getTokenAndUid() async {
    try {
      final myUserId = await StorageService.getUserId() ?? '';
      // uid — backend se milna chahiye per-user unique integer
      // Abhi ke liye userId string ko hash karke int banate hain
      _myUid = myUserId.isNotEmpty
          ? myUserId.hashCode.abs() % 100000 + 1
          : DateTime.now().millisecondsSinceEpoch % 100000 + 1;

      final response = await ApiClient.post(
        '${ApiConstants.callToken}?channel_name=$_channelName&uid=$_myUid',
        data: {},
      );
      setState(() => _token = response.data['token'] ?? '');
    } catch (_) {
      _token = '';
    }
  }

  String? _callLogId;

  Future<void> _notifyReceiver() async {
    try {
      final res = await ApiClient.post(
        '${ApiConstants.initiateCall}?receiver_id=${widget.calleeId}&channel_name=$_channelName&call_type=audio',
        data: {},
      );
      if (mounted) {
        setState(() => _callLogId = res.data['call_log_id']?.toString());
      }
    } catch (_) {}
  }

  Future<void> _initAgora() async {
    try {
      _engine = createAgoraRtcEngine();
      await _engine!.initialize(RtcEngineContext(appId: agoraAppId));
      await _engine!.setChannelProfile(
          ChannelProfileType.channelProfileCommunication);
      await _engine!.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
      await _engine!.enableAudio();
      await _engine!.disableVideo();

      _engine!.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (conn, elapsed) {
          if (mounted) setState(() {
            _isConnected = false; // wait for other user
            _isInitializing = false;
            if (!_isOutgoing) _callStatus = 'Connecting...';
          });
        },
        onUserJoined: (conn, uid, elapsed) {
          if (mounted) setState(() {
            _remoteUid = uid;
            _isConnected = true;
            _callStatus = 'Connected';
            _startTimer();
          });
        },
        onUserOffline: (conn, uid, reason) {
          if (mounted) {
            setState(() => _callStatus = 'Call Ended');
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) _endCall();
            });
          }
        },
        onError: (err, msg) {
          if (mounted) setState(() {
            _callStatus = 'Connection failed';
            _isInitializing = false;
          });
        },
      ));

      await _engine!.joinChannel(
        token: _token,
        channelId: _channelName,
        uid: _myUid,  // unique uid — not 0
        options: const ChannelMediaOptions(
          autoSubscribeAudio: true,
          publishMicrophoneTrack: true,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );

      // Earpiece default (not speaker)
      try {
        await _engine!.setDefaultAudioRouteToSpeakerphone(false);
        await _engine!.setEnableSpeakerphone(false);
      } catch (_) {}

      if (mounted) setState(() => _isInitializing = false);
    } catch (e) {
      if (mounted) setState(() {
        _isInitializing = false;
        _callStatus = 'Failed to connect';
      });
    }
  }

  void _startTimer() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted || _callStatus != 'Connected') return false;
      setState(() => _secondsElapsed++);
      return true;
    });
  }

  String get _formattedTime {
    if (_callStatus != 'Connected') return _callStatus;
    final m = _secondsElapsed ~/ 60;
    final s = _secondsElapsed % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _endCall() async {
    _connectTimer?.cancel();
    if (_isEndingCall) return;
    _isEndingCall = true;
    
    // Call end API in backend to save duration
    if (_callLogId != null) {
      try {
        await ApiClient.post(
          '${ApiConstants.callEnd}?call_log_id=$_callLogId&duration_seconds=$_secondsElapsed',
          data: {},
        );
      } catch (_) {}
    }

    try { context.read<CallState>().endCall(); } catch (_) {}
    if (_engine != null) {
      try { await _engine!.leaveChannel(); } catch (_) {}
      try { await _engine!.release(); } catch (_) {}
      _engine = null;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _toggleMute() async {
    setState(() => _isMuted = !_isMuted);
    try { await _engine?.muteLocalAudioStream(_isMuted); } catch (_) {}
  }

  Future<void> _toggleSpeaker() async {
    setState(() => _isSpeaker = !_isSpeaker);
    try { await _engine?.setEnableSpeakerphone(_isSpeaker); } catch (_) {}
  }

  @override
  void dispose() {
    _connectTimer?.cancel();
    if (!_isEndingCall) {
      try { _engine?.leaveChannel(); } catch (_) {}
      try { _engine?.release(); } catch (_) {}
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D2E1A),
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.topLeft,
            child: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: AppColors.white, size: 20),
              onPressed: _endCall,
            ),
          ),
          const Spacer(),
          _isInitializing
              ? const CircularProgressIndicator(color: AppColors.white)
              : _PulseAvatar(
              name: widget.calleeName,
              isConnected: _callStatus == 'Connected'),
          const SizedBox(height: 20),
          Text(widget.calleeName,
              style: const TextStyle(fontFamily: 'Inter', fontSize: 22,
                  fontWeight: FontWeight.w700, color: AppColors.white)),
          const SizedBox(height: 6),
          Text(_formattedTime,
              style: const TextStyle(fontFamily: 'Inter', fontSize: 14,
                  color: Colors.white60)),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 50),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _CallBtn(
                  icon: _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                  label: _isMuted ? 'Muted' : 'Mute',
                  active: _isMuted,
                  onTap: _toggleMute,
                ),
                _CallBtn(
                  icon: _isSpeaker
                      ? Icons.volume_up_rounded
                      : Icons.phone_in_talk_rounded,
                  label: _isSpeaker ? 'Speaker' : 'Earpiece',
                  active: _isSpeaker,
                  onTap: _toggleSpeaker,
                ),
                _CallBtn(
                  icon: Icons.keyboard_arrow_down_rounded,
                  label: 'Minimize',
                  onTap: () {
                    try {
                      context.read<CallState>().startCall(
                        widget.calleeName, 'audio',
                        onEnd: () => _endCall(),
                      );
                    } catch (_) {}
                    Navigator.of(context).pop();
                  },
                ),
              ]),
              const SizedBox(height: 32),
              GestureDetector(
                onTap: _endCall,
                child: Container(
                  width: 68, height: 68,
                  decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Colors.red.withOpacity(0.5), blurRadius: 16)]),
                  child: const Icon(Icons.call_end_rounded,
                      color: AppColors.white, size: 30),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ─── VIDEO CALL ───────────────────────────────────────────────────────────────
class VideoCallScreen extends StatefulWidget {
  final String calleeName;
  final String calleeId;
  final String? channelName;

  const VideoCallScreen({
    super.key,
    this.calleeName = 'User',
    this.calleeId = '',
    this.channelName,
  });

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  RtcEngine? _engine;
  bool _isMuted = false;
  bool _isCameraOff = false;
  bool _isConnected = false;
  bool _isInitializing = true;
  bool _isEngineInitialized = false;
  bool _isEndingCall = false;
  bool _isOutgoing = true;
  int _remoteUid = 0;
  int _myUid = 0;
  String _callStatus = 'Connecting...';
  String _token = '';
  late String _channelName;
  int _secondsElapsed = 0;
  Timer? _durationTimer;

  String get _formattedTime {
    final m = _secondsElapsed ~/ 60;
    final s = _secondsElapsed % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _isOutgoing = widget.channelName == null || widget.channelName!.isEmpty;
    _channelName = widget.channelName?.isNotEmpty == true
        ? widget.channelName!
        : 'video_${widget.calleeId}_${DateTime.now().millisecondsSinceEpoch}';
    _initCall();
  }

  Timer? _connectTimer;

  Future<void> _initCall() async {
    await [Permission.camera, Permission.microphone].request();
    await _getTokenAndUid();

    if (_isOutgoing && widget.calleeId.isNotEmpty) {
      try {
        final r = await ApiClient.get('/users/${widget.calleeId}/status');
        final isOnline = r.data['is_online'] == true;
        if (mounted) setState(() => _callStatus = isOnline ? 'Ringing...' : 'Calling...');
      } catch (_) {}
    }

    _connectTimer = Timer(const Duration(seconds: 60), () {
      if (mounted && !_isConnected) {
        setState(() => _callStatus = 'No Answer');
        Future.delayed(const Duration(seconds: 2), _endCall);
      }
    });

    await _initAgora();
    if (_isOutgoing && widget.calleeId.isNotEmpty) {
      await _notifyReceiver();
    }
  }

  Future<void> _getTokenAndUid() async {
    try {
      final myUserId = await StorageService.getUserId() ?? '';
      _myUid = myUserId.isNotEmpty
          ? myUserId.hashCode.abs() % 100000 + 1
          : DateTime.now().millisecondsSinceEpoch % 100000 + 1;

      final response = await ApiClient.post(
        '${ApiConstants.callToken}?channel_name=$_channelName&uid=$_myUid',
        data: {},
      );
      setState(() => _token = response.data['token'] ?? '');
    } catch (_) {
      _token = '';
    }
  }

  String? _callLogId;

  Future<void> _notifyReceiver() async {
    try {
      final res = await ApiClient.post(
        '${ApiConstants.initiateCall}?receiver_id=${widget.calleeId}&channel_name=$_channelName&call_type=video',
        data: {},
      );
      if (mounted) {
        setState(() => _callLogId = res.data['call_log_id']?.toString());
      }
    } catch (_) {}
  }

  Future<void> _initAgora() async {
    try {
      _engine = createAgoraRtcEngine();
      await _engine!.initialize(RtcEngineContext(appId: agoraAppId));
      await _engine!.setChannelProfile(
          ChannelProfileType.channelProfileCommunication);
      await _engine!.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
      await _engine!.enableVideo();
      await _engine!.enableAudio();
      await _engine!.startPreview();

      _engine!.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (conn, elapsed) {
          if (mounted) setState(() {
            _isInitializing = false;
            if (!_isOutgoing) _callStatus = 'Connecting...';
          });
        },
        onUserJoined: (conn, uid, elapsed) {
          if (mounted) setState(() {
            _remoteUid = uid;
            _isConnected = true;
            _callStatus = 'Connected';
          });
          _startTimer();
        },
        onUserOffline: (conn, uid, reason) {
          if (mounted) {
            setState(() { _remoteUid = 0; _callStatus = 'Call Ended'; });
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) _endCall();
            });
          }
        },
        onError: (err, msg) {
          if (mounted) setState(() {
            _callStatus = 'Connection failed';
            _isInitializing = false;
          });
        },
      ));

      await _engine!.joinChannel(
        token: _token,
        channelId: _channelName,
        uid: _myUid,  // unique uid
        options: const ChannelMediaOptions(
          autoSubscribeVideo: true,
          autoSubscribeAudio: true,
          publishCameraTrack: true,
          publishMicrophoneTrack: true,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );

      _isEngineInitialized = true;
      if (mounted) setState(() => _isInitializing = false);
    } catch (e) {
      if (mounted) setState(() {
        _isInitializing = false;
        _callStatus = 'Failed to connect';
      });
    }
  }

  Future<void> _endCall() async {
    _connectTimer?.cancel();
    _durationTimer?.cancel();
    if (_isEndingCall) return;
    _isEndingCall = true;
    
    // Call end API in backend to save duration
    if (_callLogId != null) {
      try {
        await ApiClient.post(
          '${ApiConstants.callEnd}?call_log_id=$_callLogId&duration_seconds=$_secondsElapsed',
          data: {},
        );
      } catch (_) {}
    }

    try { context.read<CallState>().endCall(); } catch (_) {}
    if (_engine != null) {
      try { await _engine!.leaveChannel(); } catch (_) {}
      try { await _engine!.release(); } catch (_) {}
      _engine = null;
    }
    _isEngineInitialized = false;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _toggleMute() async {
    setState(() => _isMuted = !_isMuted);
    try { await _engine?.muteLocalAudioStream(_isMuted); } catch (_) {}
  }

  Future<void> _toggleCamera() async {
    setState(() => _isCameraOff = !_isCameraOff);
    try { await _engine?.muteLocalVideoStream(_isCameraOff); } catch (_) {}
  }

  Future<void> _flipCamera() async {
    try { await _engine?.switchCamera(); } catch (_) {}
  }

  void _startTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _callStatus == 'Connected') {
        setState(() => _secondsElapsed++);
      }
    });
  }

  @override
  void dispose() {
    _connectTimer?.cancel();
    _durationTimer?.cancel();
    if (!_isEndingCall) {
      try { _engine?.leaveChannel(); } catch (_) {}
      try { _engine?.release(); } catch (_) {}
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        // Remote video — full screen
        _isConnected && _remoteUid != 0 && _engine != null
            ? AgoraVideoView(
          controller: VideoViewController.remote(
            rtcEngine: _engine!,
            canvas: VideoCanvas(uid: _remoteUid),
            connection: RtcConnection(channelId: _channelName),
          ),
        )
            : Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0xFF1A3A25), Color(0xFF0A1510)],
            ),
          ),
          child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(radius: 52, backgroundColor: AppColors.primary.withOpacity(0.3),
                child: Text(widget.calleeName.isNotEmpty ? widget.calleeName[0].toUpperCase() : 'U',
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 40,
                        fontWeight: FontWeight.w700, color: AppColors.white))),
            const SizedBox(height: 14),
            Text(_callStatus, style: const TextStyle(fontFamily: 'Inter', fontSize: 14, color: Colors.white60)),
          ])),
        ),

        // Local video — top right corner
        Positioned(
          top: MediaQuery.of(context).padding.top + 10,
          right: 12,
          child: Container(
            width: 90, height: 130,
            decoration: BoxDecoration(color: Colors.black45,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white24, width: 1.5)),
            child: _isCameraOff || !_isEngineInitialized || _engine == null
                ? const Center(child: Icon(Icons.videocam_off_rounded, color: Colors.white54, size: 28))
                : ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AgoraVideoView(
                controller: VideoViewController(
                  rtcEngine: _engine!,
                  canvas: const VideoCanvas(uid: 0),
                ),
              ),
            ),
          ),
        ),

        // Back button
        Positioned(
          top: MediaQuery.of(context).padding.top,
          left: 4,
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: AppColors.white, size: 20),
            onPressed: _endCall,
          ),
        ),

        // Callee name + status
        Positioned(
          bottom: 95, left: 16,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.calleeName,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 16,
                    fontWeight: FontWeight.w700, color: AppColors.white,
                    shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
            Text(_isConnected ? _formattedTime : _callStatus,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: Colors.white60)),
          ]),
        ),

        // Control buttons
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(
                20, 14, 20, MediaQuery.of(context).padding.bottom + 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.bottomCenter, end: Alignment.topCenter,
                  colors: [Colors.black.withOpacity(0.8), Colors.transparent]),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _VidBtn(
                  icon: _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                  active: _isMuted, onTap: _toggleMute),
              GestureDetector(
                onTap: _endCall,
                child: Container(
                  width: 60, height: 60,
                  decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Colors.red.withOpacity(0.5), blurRadius: 14)]),
                  child: const Icon(Icons.call_end_rounded, color: AppColors.white, size: 28),
                ),
              ),
              _VidBtn(
                  icon: _isCameraOff ? Icons.videocam_off_rounded : Icons.videocam_rounded,
                  active: _isCameraOff, onTap: _toggleCamera),
              _VidBtn(icon: Icons.flip_camera_ios_outlined, onTap: _flipCamera),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ─── INCOMING CALL SCREEN ─────────────────────────────────────────────────────
class IncomingCallScreen extends StatefulWidget {
  final String callerName;
  final String channelName;
  final String callType;

  const IncomingCallScreen({
    super.key,
    required this.callerName,
    required this.channelName,
    required this.callType,
  });

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _anim = Tween<double>(begin: 1.0, end: 1.12)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _accept() {
    Navigator.pop(context);
    if (widget.callType == 'video') {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => VideoCallScreen(
          calleeName: widget.callerName,
          calleeId: '',         // incoming — no need to notify
          channelName: widget.channelName,
        ),
      ));
    } else {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AudioCallScreen(
          calleeName: widget.callerName,
          calleeId: '',         // incoming — no need to notify
          channelName: widget.channelName,
        ),
      ));
    }
  }

  void _decline() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D2E1A),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFF0D2E1A), Color(0xFF051409)],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            const SizedBox(height: 60),
            // Call type badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white24),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(
                    widget.callType == 'video'
                        ? Icons.videocam_rounded
                        : Icons.call_rounded,
                    color: Colors.white70, size: 14),
                const SizedBox(width: 6),
                Text(
                    widget.callType == 'video'
                        ? 'Incoming Video Call'
                        : 'Incoming Audio Call',
                    style: const TextStyle(fontFamily: 'Inter', fontSize: 13, color: Colors.white70)),
              ]),
            ),
            const Spacer(),
            // Pulsing avatar
            AnimatedBuilder(
              animation: _anim,
              builder: (_, child) => Transform.scale(scale: _anim.value, child: child),
              child: Container(
                width: 120, height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primary.withOpacity(0.5), width: 4),
                  color: AppColors.primary.withOpacity(0.25),
                  boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.3), blurRadius: 30, spreadRadius: 5)],
                ),
                child: Center(
                  child: Text(
                      widget.callerName.isNotEmpty ? widget.callerName[0].toUpperCase() : '?',
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 48,
                          fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(widget.callerName,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 28,
                    fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 8),
            Text(widget.callType == 'video' ? 'Video Call...' : 'Audio Call...',
                style: const TextStyle(fontFamily: 'Inter', fontSize: 14, color: Colors.white54)),
            const Spacer(),
            Padding(
              padding: EdgeInsets.fromLTRB(
                  40, 0, 40, MediaQuery.of(context).padding.bottom + 50),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                Column(children: [
                  GestureDetector(
                    onTap: _decline,
                    child: Container(
                      width: 72, height: 72,
                      decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Colors.red.withOpacity(0.5), blurRadius: 20)]),
                      child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 32),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text('Decline', style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: Colors.white70)),
                ]),
                Column(children: [
                  GestureDetector(
                    onTap: _accept,
                    child: Container(
                      width: 72, height: 72,
                      decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: AppColors.success.withOpacity(0.5), blurRadius: 20)]),
                      child: Icon(
                          widget.callType == 'video'
                              ? Icons.videocam_rounded
                              : Icons.call_rounded,
                          color: Colors.white, size: 32),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text('Accept', style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: Colors.white70)),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ─── PULSE AVATAR ─────────────────────────────────────────────────────────────
class _PulseAvatar extends StatefulWidget {
  final String name;
  final bool isConnected;
  const _PulseAvatar({required this.name, required this.isConnected});
  @override
  State<_PulseAvatar> createState() => _PulseAvatarState();
}

class _PulseAvatarState extends State<_PulseAvatar>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(seconds: 1))
      ..repeat(reverse: true);
    _anim = Tween<double>(begin: 1.0, end: 1.15)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, child) => Transform.scale(
          scale: widget.isConnected ? 1.0 : _anim.value, child: child),
      child: Container(
        width: 110, height: 110,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: widget.isConnected ? AppColors.success : Colors.white24,
              width: 3),
          color: AppColors.primary.withOpacity(0.3),
        ),
        child: Center(
          child: Text(
              widget.name.isNotEmpty ? widget.name[0].toUpperCase() : 'U',
              style: const TextStyle(fontFamily: 'Inter', fontSize: 44,
                  fontWeight: FontWeight.w700, color: AppColors.white)),
        ),
      ),
    );
  }
}

// ─── CALL BUTTON ──────────────────────────────────────────────────────────────
class _CallBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  const _CallBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        Container(
          width: 54, height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? Colors.white.withOpacity(0.3)
                : Colors.white.withOpacity(0.15),
            border: active ? Border.all(color: Colors.white54, width: 1.5) : null,
          ),
          child: Icon(icon, color: AppColors.white, size: 24),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: const TextStyle(
                fontFamily: 'Inter', fontSize: 11, color: Colors.white70)),
      ]),
    );
  }
}

// ─── VIDEO BUTTON ─────────────────────────────────────────────────────────────
class _VidBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  const _VidBtn({required this.icon, required this.onTap, this.active = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 50, height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active
              ? Colors.white.withOpacity(0.3)
              : Colors.black.withOpacity(0.4),
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, color: AppColors.white, size: 22),
      ),
    );
  }
}