import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';

import '../../providers/call_state.dart';
import '../../theme/app_theme.dart';
import '../../services/api_client.dart';
import '../../services/storage_service.dart';

// ─── INCOMING CALL SCREEN ────────────────────────────────────────────────────────
class IncomingCallScreen extends StatefulWidget {
  final String callId;
  final String callerId;
  final String callerName;
  final String callerPhoto;
  final bool isVideo;

  const IncomingCallScreen({
    super.key,
    required this.callId,
    required this.callerId,
    required this.callerName,
    required this.callerPhoto,
    required this.isVideo,
  });

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> {
  Timer? _timeoutTimer;
  bool _acted = false;

  @override
  void initState() {
    super.initState();
    FlutterRingtonePlayer().playRingtone();
    _timeoutTimer = Timer(const Duration(seconds: 60), () {
      if (!_acted) _decline();
    });
    
    // Listen for cancellation from caller
    context.read<CallState>().wsEvents.listen((event) {
      if (event['type'] == 'call_ended' || event['type'] == 'call_declined') {
        if (!_acted && mounted) {
          _acted = true;
          FlutterRingtonePlayer().stop();
          Navigator.of(context).pop();
        }
      }
    });
  }

  Future<void> _accept() async {
    _acted = true;
    _timeoutTimer?.cancel();
    FlutterRingtonePlayer().stop();
    try {
      final r = await ApiClient.post('/calls/accept/${widget.callId}');
      if (r.data['agora_token'] != null && mounted) {
        final cs = context.read<CallState>();
        await cs.setIncomingCallDetails(
          channelName: widget.callId,
          token: r.data['agora_token'],
          uid: r.data['agora_uid'],
          remoteName: widget.callerName,
          remotePhoto: widget.callerPhoto,
          isVideo: widget.isVideo,
        );
        Navigator.of(context).pushReplacementNamed(
          widget.isVideo ? '/video_call' : '/audio_call',
          arguments: {'isIncoming': true},
        );
      }
    } catch (_) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _decline() async {
    _acted = true;
    _timeoutTimer?.cancel();
    FlutterRingtonePlayer().stop();
    try {
      await ApiClient.post('/calls/decline/${widget.callId}');
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    FlutterRingtonePlayer().stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.callerPhoto.isNotEmpty)
            Image.network(widget.callerPhoto, fit: BoxFit.cover),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(color: Colors.black.withOpacity(0.6)),
          ),
          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundImage: widget.callerPhoto.isNotEmpty ? NetworkImage(widget.callerPhoto) : null,
                      backgroundColor: Colors.white24,
                      child: widget.callerPhoto.isEmpty ? const Icon(Icons.person, size: 60, color: Colors.white) : null,
                    ),
                    const SizedBox(height: 20),
                    Text(widget.callerName, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 10),
                    Text('Incoming ${widget.isVideo ? 'Video' : 'Audio'} Call...', style: const TextStyle(fontSize: 18, color: Colors.white70)),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _Btn(icon: Icons.call_end, color: Colors.red, delay: 0, text: 'Decline', onTap: _decline),
                    _Btn(icon: widget.isVideo ? Icons.videocam : Icons.call, color: Colors.green, delay: 200, text: 'Accept', onTap: _accept),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback onTap;
  final int delay;

  const _Btn({required this.icon, required this.color, required this.text, required this.onTap, this.delay = 0});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: [BoxShadow(color: color.withOpacity(0.5), blurRadius: 15, spreadRadius: 2)]),
            child: Icon(icon, color: Colors.white, size: 36),
          ),
        ),
        const SizedBox(height: 12),
        Text(text, style: const TextStyle(color: Colors.white, fontSize: 16)),
      ],
    );
  }
}

// ─── AUDIO CALL SCREEN ──────────────────────────────────────────────────────────
class AudioCallScreen extends StatefulWidget {
  final String? name;
  final String? userId; // For outgoing
  final bool isIncoming;

  const AudioCallScreen({super.key, this.name, this.userId, this.isIncoming = false});

  @override
  State<AudioCallScreen> createState() => _AudioCallScreenState();
}

class _AudioCallScreenState extends State<AudioCallScreen> {
  Timer? _timeoutTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initCall());
  }

  Future<void> _initCall() async {
    final cs = context.read<CallState>();
    
    // Auto-end after 60s if remote never joins (only for outgoing caller)
    if (!widget.isIncoming) {
      _timeoutTimer = Timer(const Duration(seconds: 60), () {
        if (cs.status != CallStatus.connected) {
          _endCall();
        }
      });
    }

    if (widget.isIncoming) {
      // Tokens and details already stored in CallState by IncomingCallScreen
      await cs.joinAudioCall();
    } else {
      if (cs.status == CallStatus.connected) return; // already active (minimized)
      
      try {
        cs.remoteName = widget.name ?? 'Unknown';
        final r = await ApiClient.post('/calls/initiate', data: {
          'receiver_id': widget.userId,
          'call_type': 'audio'
        });
        await cs.setOutgoingCallDetails(
          channelName: r.data['channel_name'],
          token: r.data['agora_token'],
          uid: r.data['agora_uid'],
          remoteName: widget.name ?? 'Unknown',
          remotePhoto: r.data['receiver_photo'] ?? '',
          isVideo: false,
        );
        await cs.joinAudioCall();
      } catch (e) {
        if (mounted) Navigator.pop(context);
      }
    }
  }

  void _endCall() async {
    _timeoutTimer?.cancel();
    context.read<CallState>().endCallLocally();
    Navigator.of(context).pop();
  }

  void _minimize() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Call running in background'),
      backgroundColor: AppColors.primary,
      duration: Duration(seconds: 2),
    ));
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: SafeArea(
        child: Consumer<CallState>(builder: (context, cs, _) {
          String statusTxt = 'Calling...';
          if (cs.status == CallStatus.ringing) statusTxt = 'Ringing...';
          if (cs.status == CallStatus.connected) statusTxt = cs.durationString;
          if (cs.status == CallStatus.ended) statusTxt = 'Call Ended';

          // Pop if ended remotely
          if (cs.status == CallStatus.ended) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && ModalRoute.of(context)?.isCurrent == true) {
                Navigator.pop(context);
              }
            });
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    IconButton(icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 36), onPressed: _minimize),
                    const Expanded(child: Center()),
                    const SizedBox(width: 48), // balance
                  ],
                ),
              ),
              const Spacer(),
              CircleAvatar(
                radius: 80,
                backgroundImage: cs.remotePhoto.isNotEmpty ? NetworkImage(cs.remotePhoto) : null,
                backgroundColor: Colors.white24,
                child: cs.remotePhoto.isEmpty ? const Icon(Icons.person, size: 80, color: Colors.white) : null,
              ),
              const SizedBox(height: 30),
              Text(cs.remoteName, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 10),
              Text(statusTxt, style: const TextStyle(fontSize: 18, color: Colors.white70)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.only(bottom: 40),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _ControlBtn(
                      icon: cs.isMuted ? Icons.mic_off : Icons.mic,
                      color: cs.isMuted ? Colors.white : Colors.white24,
                      iconColor: cs.isMuted ? AppColors.primaryDark : Colors.white,
                      onTap: () => cs.toggleMute(),
                    ),
                    _ControlBtn(
                      icon: Icons.call_end,
                      color: Colors.red,
                      iconColor: Colors.white,
                      size: 72,
                      iconSize: 36,
                      onTap: _endCall,
                    ),
                    _ControlBtn(
                      icon: cs.isSpeaker ? Icons.volume_up : Icons.volume_down,
                      color: cs.isSpeaker ? Colors.white : Colors.white24,
                      iconColor: cs.isSpeaker ? AppColors.primaryDark : Colors.white,
                      onTap: () => cs.toggleSpeaker(),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

// ─── VIDEO CALL SCREEN ──────────────────────────────────────────────────────────
class VideoCallScreen extends StatefulWidget {
  final String? name;
  final String? userId; // For outgoing
  final bool isIncoming;

  const VideoCallScreen({super.key, this.name, this.userId, this.isIncoming = false});

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  Timer? _timeoutTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initCall());
  }

  Future<void> _initCall() async {
    final cs = context.read<CallState>();
    
    // Auto-end after 60s if remote never joins (only for outgoing caller)
    if (!widget.isIncoming) {
      _timeoutTimer = Timer(const Duration(seconds: 60), () {
        if (cs.status != CallStatus.connected) {
          _endCall();
        }
      });
    }

    if (widget.isIncoming) {
      await cs.joinVideoCall();
    } else {
      if (cs.status == CallStatus.connected) return; // already active (minimized)
      
      try {
        cs.remoteName = widget.name ?? 'Unknown';
        final r = await ApiClient.post('/calls/initiate', data: {
          'receiver_id': widget.userId,
          'call_type': 'video'
        });
        await cs.setOutgoingCallDetails(
          channelName: r.data['channel_name'],
          token: r.data['agora_token'],
          uid: r.data['agora_uid'],
          remoteName: widget.name ?? 'Unknown',
          remotePhoto: r.data['receiver_photo'] ?? '',
          isVideo: true,
        );
        await cs.joinVideoCall();
      } catch (e) {
        if (mounted) Navigator.pop(context);
      }
    }
  }

  void _endCall() async {
    _timeoutTimer?.cancel();
    context.read<CallState>().endCallLocally();
    Navigator.of(context).pop();
  }

  void _minimize() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Call running in background'),
      backgroundColor: AppColors.primary,
      duration: Duration(seconds: 2),
    ));
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Consumer<CallState>(builder: (context, cs, _) {
        if (cs.status == CallStatus.ended) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && ModalRoute.of(context)?.isCurrent == true) {
              Navigator.pop(context);
            }
          });
        }

        return Stack(
          children: [
            // Remote Video Background
            if (cs.status == CallStatus.connected && cs.remoteUid != null)
              SizedBox.expand(
                child: AgoraVideoView(
                  controller: VideoViewController.remote(
                    rtcEngine: cs.engine!,
                    canvas: VideoCanvas(uid: cs.remoteUid),
                    connection: RtcConnection(channelId: cs.channelName),
                  ),
                ),
              )
            else
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 60,
                      backgroundImage: cs.remotePhoto.isNotEmpty ? NetworkImage(cs.remotePhoto) : null,
                      backgroundColor: Colors.white24,
                      child: cs.remotePhoto.isEmpty ? const Icon(Icons.person, size: 60, color: Colors.white) : null,
                    ),
                    const SizedBox(height: 20),
                    Text(cs.remoteName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 10),
                    Text(cs.status == CallStatus.ringing ? 'Ringing...' : 'Calling...', style: const TextStyle(fontSize: 16, color: Colors.white70)),
                  ],
                ),
              ),

            // Local Video Floating Window
            if (cs.status == CallStatus.connected || cs.isVideoOff == false)
              Positioned(
                top: 60,
                right: 20,
                child: GestureDetector(
                  onTap: () => cs.switchCamera(),
                  child: Container(
                    width: 110,
                    height: 150,
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white30, width: 1)
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: cs.isVideoOff
                      ? const Center(child: Icon(Icons.videocam_off, color: Colors.white))
                      : AgoraVideoView(
                          controller: VideoViewController(
                            rtcEngine: cs.engine!,
                            canvas: const VideoCanvas(uid: 0),
                          ),
                        ),
                  ),
                ),
              ),

            // Top controls (minimize)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    IconButton(icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 36), onPressed: _minimize),
                    if (cs.status == CallStatus.connected) ...[
                      const Expanded(child: SizedBox()),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(16)),
                        child: Text(cs.durationString, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                      const Spacer(),
                      const SizedBox(width: 48), // padding diff
                    ]
                  ],
                ),
              ),
            ),

            // Bottom controls
            Positioned(
              bottom: 40,
              left: 20,
              right: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _ControlBtn(
                    icon: cs.isVideoOff ? Icons.videocam_off : Icons.videocam,
                    color: cs.isVideoOff ? Colors.white : Colors.black54,
                    iconColor: cs.isVideoOff ? Colors.black : Colors.white,
                    onTap: () => cs.toggleVideo(),
                  ),
                  _ControlBtn(
                    icon: cs.isMuted ? Icons.mic_off : Icons.mic,
                    color: cs.isMuted ? Colors.white : Colors.black54,
                    iconColor: cs.isMuted ? Colors.black : Colors.white,
                    onTap: () => cs.toggleMute(),
                  ),
                  _ControlBtn(
                    icon: Icons.call_end,
                    color: Colors.red,
                    iconColor: Colors.white,
                    size: 64,
                    iconSize: 32,
                    onTap: _endCall,
                  ),
                  _ControlBtn(
                    icon: Icons.cameraswitch,
                    color: Colors.black54,
                    iconColor: Colors.white,
                    onTap: () => cs.switchCamera(),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _ControlBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color iconColor;
  final double size;
  final double iconSize;
  final VoidCallback onTap;

  const _ControlBtn({
    required this.icon,
    required this.color,
    required this.iconColor,
    this.size = 56,
    this.iconSize = 28,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: iconSize),
      ),
    );
  }
}