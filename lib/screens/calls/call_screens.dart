import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import '../../providers/call_state.dart';
import '../../theme/app_theme.dart';
import '../../services/api_client.dart';

class AudioCallScreen extends StatefulWidget {
  final String? name;
  final String? userId;
  final bool isIncoming;
  const AudioCallScreen({super.key, this.name, this.userId, this.isIncoming = false});

  @override
  State<AudioCallScreen> createState() => _AudioCallScreenState();
}

class _AudioCallScreenState extends State<AudioCallScreen> with WidgetsBindingObserver {
  Timer? _timeoutTimer;
  bool _minimized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initCall());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // App background gaya — call end mat karo
  }

  Future<void> _initCall() async {
    final cs = context.read<CallState>();
    if (!widget.isIncoming) {
      _timeoutTimer = Timer(const Duration(seconds: 60), () {
        if (cs.status != CallStatus.connected) _endCall();
      });
    }

    if (widget.isIncoming) {
      await cs.joinAudioCall();
    } else {
      if (cs.status == CallStatus.connected) return;
      try {
        cs.remoteName = widget.name ?? 'Unknown';
        final r = await ApiClient.post('/calls/initiate', data: {
          'receiver_id': widget.userId,
          'call_type': 'audio',
        });
        await cs.setOutgoingCallDetails(
          channelName: r.data['channel_name'],
          token: r.data['agora_token'],
          uid: r.data['agora_uid'].toString(),
          remoteName: widget.name ?? 'Unknown',
          remotePhoto: r.data['receiver_photo'] ?? '',
          isVideo: false,
        );
        await cs.joinAudioCall();
      } catch (e) {
        debugPrint('AudioCall init error: $e');
        if (mounted) Navigator.pop(context);
      }
    }
  }

  void _endCall() {
    _timeoutTimer?.cancel();
    context.read<CallState>().endCallLocally();
    if (mounted) Navigator.of(context).pop();
  }

  void _minimize() {
    // Sirf screen pop — call end nahi
    _minimized = true;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timeoutTimer?.cancel();
    // minimize hua hai to end mat karo
    if (!_minimized) {
      // already popped naturally — kuch nahi karna
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        _minimize();
        return false;
      },
      child: Scaffold(
        backgroundColor: AppColors.primaryDark,
        body: SafeArea(
          child: Consumer<CallState>(builder: (context, cs, _) {
            if (cs.status == CallStatus.ended) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && ModalRoute.of(context)?.isCurrent == true) {
                  Navigator.pop(context);
                }
              });
            }

            String statusTxt = 'Calling...';
            if (cs.status == CallStatus.ringing) statusTxt = 'Ringing...';
            if (cs.status == CallStatus.connected) statusTxt = cs.durationString;
            if (cs.status == CallStatus.ended) statusTxt = 'Call Ended';

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 36),
                        onPressed: _minimize,
                      ),
                      const Spacer(),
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
                const SizedBox(height: 24),
                Text(cs.remoteName,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 8),
                Text(statusTxt,
                    style: const TextStyle(fontSize: 16, color: Colors.white70)),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 48),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _ControlBtn(
                        icon: cs.isMuted ? Icons.mic_off : Icons.mic,
                        color: cs.isMuted ? Colors.white : Colors.white24,
                        iconColor: cs.isMuted ? AppColors.primaryDark : Colors.white,
                        label: cs.isMuted ? 'Unmute' : 'Mute',
                        onTap: () => cs.toggleMute(),
                      ),
                      _ControlBtn(
                        icon: Icons.call_end,
                        color: Colors.red,
                        iconColor: Colors.white,
                        size: 72,
                        iconSize: 36,
                        label: 'End',
                        onTap: _endCall,
                      ),
                      _ControlBtn(
                        icon: cs.isSpeaker ? Icons.volume_up : Icons.volume_off,
                        color: cs.isSpeaker ? Colors.white : Colors.white24,
                        iconColor: cs.isSpeaker ? AppColors.primaryDark : Colors.white,
                        label: 'Speaker',
                        onTap: () => cs.toggleSpeaker(),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class VideoCallScreen extends StatefulWidget {
  final String? name;
  final String? userId;
  final bool isIncoming;
  const VideoCallScreen({super.key, this.name, this.userId, this.isIncoming = false});

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> with WidgetsBindingObserver {
  Timer? _timeoutTimer;
  bool _minimized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initCall());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {}

  Future<void> _initCall() async {
    final cs = context.read<CallState>();
    if (!widget.isIncoming) {
      _timeoutTimer = Timer(const Duration(seconds: 60), () {
        if (cs.status != CallStatus.connected) _endCall();
      });
    }

    if (widget.isIncoming) {
      await cs.joinVideoCall();
    } else {
      if (cs.status == CallStatus.connected) return;
      try {
        cs.remoteName = widget.name ?? 'Unknown';
        final r = await ApiClient.post('/calls/initiate', data: {
          'receiver_id': widget.userId,
          'call_type': 'video',
        });
        await cs.setOutgoingCallDetails(
          channelName: r.data['channel_name'],
          token: r.data['agora_token'],
          uid: r.data['agora_uid'].toString(),
          remoteName: widget.name ?? 'Unknown',
          remotePhoto: r.data['receiver_photo'] ?? '',
          isVideo: true,
        );
        await cs.joinVideoCall();
      } catch (e) {
        debugPrint('VideoCall init error: $e');
        if (mounted) Navigator.pop(context);
      }
    }
  }

  void _endCall() {
    _timeoutTimer?.cancel();
    context.read<CallState>().endCallLocally();
    if (mounted) Navigator.of(context).pop();
  }

  void _minimize() {
    _minimized = true;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timeoutTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        _minimize();
        return false;
      },
      child: Scaffold(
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
              // Remote video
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
                        radius: 64,
                        backgroundImage: cs.remotePhoto.isNotEmpty ? NetworkImage(cs.remotePhoto) : null,
                        backgroundColor: Colors.white24,
                        child: cs.remotePhoto.isEmpty ? const Icon(Icons.person, size: 64, color: Colors.white) : null,
                      ),
                      const SizedBox(height: 20),
                      Text(cs.remoteName,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                      const SizedBox(height: 8),
                      Text(cs.status == CallStatus.ringing ? 'Ringing...' : 'Calling...',
                          style: const TextStyle(fontSize: 16, color: Colors.white70)),
                    ],
                  ),
                ),

              // Local video
              if (cs.engine != null)
                Positioned(
                  top: 60,
                  right: 16,
                  child: GestureDetector(
                    onTap: () => cs.switchCamera(),
                    child: Container(
                      width: 100,
                      height: 140,
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white30),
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

              // Top bar
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white, size: 36),
                        onPressed: _minimize,
                      ),
                      if (cs.status == CallStatus.connected) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                              color: Colors.black54, borderRadius: BorderRadius.circular(16)),
                          child: Text(cs.durationString,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        ),
                        const Spacer(),
                        const SizedBox(width: 48),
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
                      label: cs.isVideoOff ? 'Cam Off' : 'Cam On',
                      onTap: () => cs.toggleVideo(),
                    ),
                    _ControlBtn(
                      icon: cs.isMuted ? Icons.mic_off : Icons.mic,
                      color: cs.isMuted ? Colors.white : Colors.black54,
                      iconColor: cs.isMuted ? Colors.black : Colors.white,
                      label: cs.isMuted ? 'Unmute' : 'Mute',
                      onTap: () => cs.toggleMute(),
                    ),
                    _ControlBtn(
                      icon: Icons.call_end,
                      color: Colors.red,
                      iconColor: Colors.white,
                      size: 64,
                      iconSize: 32,
                      label: 'End',
                      onTap: _endCall,
                    ),
                    _ControlBtn(
                      icon: Icons.cameraswitch,
                      color: Colors.black54,
                      iconColor: Colors.white,
                      label: 'Flip',
                      onTap: () => cs.switchCamera(),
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

class _ControlBtn extends StatelessWidget {
  final IconData icon;
  final Color color, iconColor;
  final double size, iconSize;
  final String label;
  final VoidCallback onTap;

  const _ControlBtn({
    required this.icon,
    required this.color,
    required this.iconColor,
    required this.label,
    required this.onTap,
    this.size = 56,
    this.iconSize = 26,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: iconSize),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}