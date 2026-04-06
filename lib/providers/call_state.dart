import 'dart:async';
import 'package:flutter/material.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import '../utils/app_constants.dart';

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

  final StreamController<Map<String, dynamic>> _wsController =
  StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get wsEvents => _wsController.stream;

  String get durationString {
    final m = (_seconds ~/ 60).toString().padLeft(2, '0');
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void dispatchWsEvent(Map<String, dynamic> event) {
    final type = event['type'];
    if (type == 'call_ended' || type == 'call_declined') {
      endCallLocally();
    } else if (type == 'call_accepted') {
      status = CallStatus.connected;
      notifyListeners();
    } else if (type == 'call_ringing') {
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

  Future<void> joinAudioCall() async => await _initAgora(false);
  Future<void> joinVideoCall() async => await _initAgora(true);

  Future<void> _initAgora(bool isVideo) async {
    if (engine != null) return;
    try {
      engine = createAgoraRtcEngine();
      await engine!.initialize(RtcEngineContext(appId: AppConstants.agoraAppId));

      engine!.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (conn, elapsed) {
          debugPrint('AGORA joined OK');
        },
        onUserJoined: (conn, remoteUid, elapsed) {
          this.remoteUid = remoteUid;
          status = CallStatus.connected;
          _startTimer();
          notifyListeners();
        },
        onUserOffline: (conn, remoteUid, reason) {
          endCallLocally();
        },
        onError: (err, msg) {
          debugPrint('AGORA ERROR: $err - $msg');
        },
      ));

      if (isVideo) {
        await engine!.enableVideo();
        await engine!.startPreview();
      } else {
        await engine!.enableAudio();
        await engine!.disableVideo();
      }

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

      // speakerphone AFTER joinChannel
      await Future.delayed(const Duration(milliseconds: 500));
      try {
        isSpeaker = isVideo;
        await engine!.setEnableSpeakerphone(isVideo);
      } catch (_) {}

    } catch (e) {
      debugPrint('AGORA EXCEPTION: $e');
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

  void switchCamera() => engine?.switchCamera();

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _seconds++;
      _updateNotification();
      notifyListeners();
    });
    _updateNotification();
  }

  Future<void> _updateNotification() async {
    if (status != CallStatus.connected) return;
    await _localNotif.show(
      999,
      '${isVideoCall ? '📹' : '📞'} Call with $remoteName',
      durationString,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'robina_call_active', 'Active Call',
          channelDescription: 'Ongoing call',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          onlyAlertOnce: true,
          showWhen: false,
          color: Color(0xFF0E3672),
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: false,
          presentBadge: false,
          presentSound: false,
        ),
      ),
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