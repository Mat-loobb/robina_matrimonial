import 'dart:async';
import 'package:flutter/material.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';

enum CallStatus { calling, ringing, connected, ended }

class CallState extends ChangeNotifier {
  CallStatus status = CallStatus.calling;
  RtcEngine? engine;
  int? remoteUid;
  String remoteName = 'Unknown';
  String remotePhoto = '';
  String channelName = '';
  String rtcToken = '';
  int localUid = 0;
  bool isVideoOff = false;
  bool isMuted = false;
  bool isSpeaker = true;
  bool isVideoCall = false;

  Timer? _timer;
  int _seconds = 0;
  final FlutterLocalNotificationsPlugin _localNotif = FlutterLocalNotificationsPlugin();

  final StreamController<Map<String, dynamic>> _wsController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get wsEvents => _wsController.stream;

  String get durationString {
    final m = (_seconds ~/ 60).toString().padLeft(2, '0');
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void dispatchWsEvent(Map<String, dynamic> event) {
    if (event['type'] == 'call_ended' || event['type'] == 'call_declined') {
      endCallLocally();
    } else if (event['type'] == 'call_accepted') {
      status = CallStatus.connected;
      notifyListeners();
    } else if (event['type'] == 'call_ringing') {
      if (status == CallStatus.calling) {
        status = CallStatus.ringing;
        notifyListeners();
      }
    }
    _wsController.add(event);
  }

  Future<void> setOutgoingCallDetails({
    required String channelName,
    required String token,
    required String uid,
    required String remoteName,
    required String remotePhoto,
    required bool isVideo,
  }) async {
    this.channelName = channelName;
    this.rtcToken = token;
    this.localUid = int.tryParse(uid) ?? 0;
    this.remoteName = remoteName;
    this.remotePhoto = remotePhoto;
    this.isVideoCall = isVideo;
    this.status = CallStatus.calling;
    this.remoteUid = null;
    this._seconds = 0;
    notifyListeners();
  }

  Future<void> setIncomingCallDetails({
    required String channelName,
    required String token,
    required String uid,
    required String remoteName,
    required String remotePhoto,
    required bool isVideo,
  }) async {
    this.channelName = channelName;
    this.rtcToken = token;
    this.localUid = int.tryParse(uid) ?? 0;
    this.remoteName = remoteName;
    this.remotePhoto = remotePhoto;
    this.isVideoCall = isVideo;
    this.status = CallStatus.ringing;
    this.remoteUid = null;
    this._seconds = 0;
    notifyListeners();
  }

  Future<void> joinAudioCall() async {
    await _initAgora(false);
  }

  Future<void> joinVideoCall() async {
    await _initAgora(true);
  }

  Future<void> _initAgora(bool isVideo) async {
    if (engine != null) return;

    try {
      engine = createAgoraRtcEngine();
      // NOTE: Using placeholder or known app id since AppConstants.agoraAppId not found
      await engine!.initialize(const RtcEngineContext(appId: 'eaebb3992d9d45e5ae117185cd5c67e5')); 

      engine!.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
             // local joined
          },
          onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
            this.remoteUid = remoteUid;
            this.status = CallStatus.connected;
            _startTimer();
            notifyListeners();
          },
          onUserOffline: (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
            endCallLocally();
          },
        ),
      );

      if (isVideo) {
        await engine!.enableVideo();
        await engine!.startPreview();
      } else {
        await engine!.enableAudio();
        await engine!.disableVideo();
      }
      
      this.isSpeaker = isVideo;
      await engine!.setEnableSpeakerphone(isVideo);

      await engine!.joinChannel(
        token: rtcToken,
        channelId: channelName,
        uid: localUid,
        options: ChannelMediaOptions(
          autoSubscribeAudio: true,
          autoSubscribeVideo: isVideo,
          publishMicrophoneTrack: true,
          publishCameraTrack: isVideo,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );

    } catch (e) {
      endCallLocally();
    }
  }

  void toggleMute() {
    isMuted = !isMuted;
    engine?.muteLocalAudioStream(isMuted);
    notifyListeners();
  }

  void toggleVideo() {
    isVideoOff = !isVideoOff;
    engine?.muteLocalVideoStream(isVideoOff);
    notifyListeners();
  }

  void toggleSpeaker() {
    isSpeaker = !isSpeaker;
    engine?.setEnableSpeakerphone(isSpeaker);
    notifyListeners();
  }

  void switchCamera() {
    engine?.switchCamera();
  }
  
  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      _seconds++;
      _updateNotification();
      notifyListeners();
    });
    _updateNotification();
  }

  Future<void> _updateNotification() async {
    if (status != CallStatus.connected) return;
    final icon = isVideoCall ? '📹' : '📞';

    const android = AndroidNotificationDetails(
      'robina_call_active',
      'Active Call',
      channelDescription: 'Ongoing call duration',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      onlyAlertOnce: true,
      showWhen: false,
      color: Color(0xFF0E3672),
    );
    const ios = DarwinNotificationDetails(
      presentAlert: false,
      presentBadge: false,
      presentSound: false,
    );

    const NotificationDetails details = NotificationDetails(android: android, iOS: ios);

    await _localNotif.show(
      999,
      '$icon Call with $remoteName',
      durationString,
      details,
    );
  }

  void endCallLocally() {
    if (status == CallStatus.ended) return;
    status = CallStatus.ended;
    _timer?.cancel();
    _timer = null;
    _localNotif.cancel(999);
    engine?.leaveChannel();
    engine?.release();
    engine = null;
    FlutterRingtonePlayer().stop();
    notifyListeners();
  }
  
  @override
  void dispose() {
    _wsController.close();
    super.dispose();
  }
}
