import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import 'theme/app_theme.dart';
import 'utils/app_constants.dart';
import 'services/storage_service.dart';
import 'services/api_client.dart';
import 'screens/onboarding/splash_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/signup_screen.dart';
import 'screens/profile_setup/profile_setup_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/home/user_detail_screen.dart';
import 'screens/matches/matches_screen.dart';
import 'screens/interest/interest_requests_screen.dart';
import 'screens/inbox/inbox_screen.dart';
import 'screens/inbox/chat_screen.dart';
import 'screens/inbox/blocked_users_screen.dart';
import 'screens/calls/call_screens.dart';
import 'screens/filter/filter_screen.dart';
import 'screens/profile/my_profile_screen.dart';
import 'screens/premium/premium_screen.dart';
import 'screens/settings/settings_screen.dart' hide HelpSupportScreen;
import 'providers/auth_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/call_state.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/profile/profile_views_screen.dart';

// ─── Local notifications plugin (foreground mein show karne ke liye) ─────────
final FlutterLocalNotificationsPlugin _localNotif =
FlutterLocalNotificationsPlugin();

// ─── Background FCM handler — top level function zaroori ─────────────────────
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (message.data['type'] == 'call') {
    await _showCallkitIncoming(message.data);
  }
}

// ─── Callkit incoming — WhatsApp style ───────────────────────────────────────
Future<void> _showCallkitIncoming(Map<String, dynamic> data) async {
  final callUuid =
  (data['call_log_id'] != null && data['call_log_id'].toString().isNotEmpty)
      ? data['call_log_id'].toString()
      : const Uuid().v4();

  final params = CallKitParams(
    id: callUuid,
    nameCaller: data['caller_name'] ?? 'Unknown',
    appName: 'Robina Matrimonial',
    type: data['call_type'] == 'video' ? 1 : 0,
    duration: 30000,
    textAccept: 'Accept',
    textDecline: 'Decline',
    extra: {
      'caller_id': data['caller_id'] ?? '',
      'channel_id': data['channel_id'] ?? '',
      'call_type': data['call_type'] ?? 'audio',
      'caller_name': data['caller_name'] ?? '',
      'call_log_id': callUuid,
    },
    android: const AndroidParams(
      isCustomNotification: true,
      isShowLogo: false,
      ringtonePath: 'system_ringtone_default',
      backgroundColor: '#0E3672',
      actionColor: '#4CAF50',
      textColor: '#ffffff',
      incomingCallNotificationChannelName: "Incoming Call",
      missedCallNotificationChannelName: "Missed Call",
    ),
    ios: const IOSParams(
      iconName: 'CallKitLogo',
      handleType: 'generic',
      supportsVideo: true,
      maximumCallGroups: 1,
      maximumCallsPerCallGroup: 1,
      audioSessionMode: 'default',
      audioSessionActive: true,
      audioSessionPreferredSampleRate: 44100.0,
      audioSessionPreferredIOBufferDuration: 0.005,
      supportsDTMF: false,
      supportsHolding: false,
      supportsGrouping: false,
      supportsUngrouping: false,
      ringtonePath: 'system_ringtone_default',
    ),
  );

  await FlutterCallkitIncoming.showCallkitIncoming(params);
}

// ─── MAIN ─────────────────────────────────────────────────────────────────────
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

  // Local notifications init — foreground mein show karne ke liye
  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  const iosInit = DarwinInitializationSettings();
  await _localNotif.initialize(
    const InitializationSettings(android: androidInit, iOS: iosInit),
    onDidReceiveNotificationResponse: (details) {
      // Notification tap pe handle
      if (details.payload != null) {
        try {
          final data = jsonDecode(details.payload!);
          _handleNotificationTap(data);
        } catch (_) {}
      }
    },
  );

  // Android notification channel
  const channel = AndroidNotificationChannel(
    'robina_general',
    'Robina Notifications',
    description: 'Messages, interests, profile views',
    importance: Importance.high,
  );
  await _localNotif
      .resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => CallState()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
      ],
      child: const RobinaApp(),
    ),
  );
}

// ─── Notification tap handler — global (background + foreground) ──────────────
void _handleNotificationTap(Map<String, dynamic> data) {
  final nav = RobinaApp.navigatorKey.currentState;
  if (nav == null) return;
  final type = data['type'];
  switch (type) {
    case 'call':
      // ✅ WhatsApp style: notification tap pe CallKit Accept/Decline UI dikhao
      // Direct call screen open karna galat tha — user ko Accept/Decline nahi milta tha
      _showCallkitIncoming(data);
      break;
    case 'message':
      nav.pushNamed(AppRoutes.inbox);
      break;
    case 'interest':
    case 'interest_accepted':
      nav.pushNamed(AppRoutes.interestRequests);
      break;
    case 'profile_view':
      nav.pushNamed(AppRoutes.profileViews);
      break;
    default:
      nav.pushNamed(AppRoutes.notifications);
  }
}

// ─── Show local notification (foreground) ────────────────────────────────────
Future<void> _showLocalNotification(RemoteMessage message) async {
  final notif = message.notification;
  String title = notif?.title ?? '';
  String body = notif?.body ?? '';

  // ✅ Data-only message handle karo
  if (title.isEmpty) title = message.data['title'] ?? 'New Notification';
  if (body.isEmpty) body = message.data['body'] ?? message.data['content'] ?? '';

  if (title.isEmpty && body.isEmpty) return;

  await _localNotif.show(
    message.hashCode,
    title,
    body,
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'robina_general',
        'Robina Notifications',
        channelDescription: 'Messages, interests, profile views',
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        // ✅ Add sound/vibration for importance
        playSound: true,
        enableVibration: true,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    ),
    payload: jsonEncode(message.data),
  );
}

// ─── ROBINA APP ───────────────────────────────────────────────────────────────
class RobinaApp extends StatefulWidget {
  const RobinaApp({super.key});

  // FIX: Single navigatorKey — used everywhere
  static final GlobalKey<NavigatorState> navigatorKey =
  GlobalKey<NavigatorState>();

  @override
  State<RobinaApp> createState() => _RobinaAppState();
}

class _RobinaAppState extends State<RobinaApp> {
  @override
  void initState() {
    super.initState();
    // FIX: ApiClient ko same navigatorKey do — 401 redirect kaam karega
    ApiClient.navigatorKey = RobinaApp.navigatorKey;

    // Delay 1: FCM + CallKit — heavy native plugins (800ms delay)
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      _setupFCM();
      _setupCallKit();
    });

    // Delay 2: WebSocket — only connect if user is already logged in
    // Using 1.5s to ensure token is readable after StorageService init
    Future.delayed(const Duration(milliseconds: 1500), () async {
      if (!mounted) return;
      final token = await StorageService.getToken();
      if (token != null && token.isNotEmpty && mounted) {
        Provider.of<ChatProvider>(context, listen: false).connectWs();
      }
    });
  }

  // ─── FCM Setup ──────────────────────────────────────────────
  void _setupFCM() async {
    final messaging = FirebaseMessaging.instance;

    await messaging.requestPermission(alert: true, badge: true, sound: true);

    // Save token
    final token = await messaging.getToken();
    if (token != null) await _saveFcmToken(token);

    messaging.onTokenRefresh.listen((t) => _saveFcmToken(t));

    // FIX: Foreground — show local notification for ALL types
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final type = message.data['type'];
      if (type == 'call') {
        
        await _showCallkitIncoming(message.data);
      } else if (type == 'message') {
        // Agar user usi chat ke ander betha hai tou oper notification mat dikhao
        final cid = message.data['conversation_id'];
        final cp = context.read<ChatProvider>();
        if (cp.activeConversationId.isNotEmpty && cp.activeConversationId == cid) {
          return; // Ignore local notification
        }
        await _showLocalNotification(message);
      } else {
        // Message / interest / profile_view = local notification
        await _showLocalNotification(message);
      }
    });

    // Background tap
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handleNotificationTap(message.data);
    });

    // App killed state se call notification tap karne pe
    final initial = await messaging.getInitialMessage();
    if (initial != null) {
      Future.delayed(const Duration(seconds: 1), () {
        if (initial.data['type'] == 'call') {
          // ✅ Killed state mein bhi CallKit Accept/Decline UI dikhao
          _showCallkitIncoming(initial.data);
        } else {
          _handleNotificationTap(initial.data);
        }
      });
    }
  }

  Future<void> _saveFcmToken(String token) async {
    try {
      final authToken = await StorageService.getToken();
      if (authToken == null || authToken.isEmpty) return;
      await http.post(
        Uri.parse('${AppConstants.baseUrl}/notifications/save-token'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $authToken',
        },
        body: jsonEncode({'fcm_token': token}),
      );
    } catch (_) {}
  }

  // ─── CallKit Setup ──────────────────────────────────────────
  void _setupCallKit() {
    // activeCalls check \u2014 non-blocking microtask (Killed state launch)
    Future.microtask(() async {
      try {
        final calls = await FlutterCallkitIncoming.activeCalls();
        if (calls is List && calls.isNotEmpty) {
          final extra = calls[0]['extra'] as Map? ?? {};
          final callLogId = extra['call_log_id']?.toString() ?? '';
          if (callLogId.isNotEmpty) _acceptCall(callLogId);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            RobinaApp.navigatorKey.currentState?.pushNamed(
              extra['call_type'] == 'video' ? AppRoutes.videoCall : AppRoutes.audioCall,
              arguments: {
                'name': extra['caller_name'] ?? 'User',
                'userId': extra['caller_id'] ?? '',
                'channelName': extra['channel_id'] ?? '',
                'callLogId': callLogId,
              },
            );
          });
        }
      } catch (_) {}
    });

    // Register event listener immediately (non-blocking)
    FlutterCallkitIncoming.onEvent.listen((CallEvent? event) {
      if (event == null) return;
      final extra = event.body['extra'] as Map? ?? {};
      switch (event.event) {
        case Event.actionCallAccept:
          final channelName = extra['channel_id']?.toString() ?? '';
          final callerId = extra['caller_id']?.toString() ?? '';
          final callLogId = extra['call_log_id']?.toString() ?? '';
          
          if (callLogId.isNotEmpty) {
            _acceptCall(callLogId);
          }

          if (channelName.isNotEmpty) {
            StorageService.getUserId().then((myId) {
              if (callerId != (myId ?? '___')) {
                final nav = RobinaApp.navigatorKey.currentState;
                nav?.pushNamed(
                  extra['call_type'] == 'video' ? AppRoutes.videoCall : AppRoutes.audioCall,
                  arguments: {
                    'name': extra['caller_name'] ?? 'User',
                    'userId': callerId,
                    'channelName': channelName,
                    'callLogId': callLogId,
                  },
                );
              }
            });
          }
          break;
        case Event.actionCallDecline:
          _declineCall(extra['call_log_id']?.toString() ?? '');
          break;
        case Event.actionCallEnded:
        case Event.actionCallTimeout:
          // Call end/timeout pe screen pop karo
          final nav = RobinaApp.navigatorKey.currentState;
          if (nav != null && nav.canPop()) {
            try { nav.pop(); } catch (_) {}
          }
          break;
        default:
          break;
      }
    });
  }

  Future<void> _acceptCall(String callLogId) async {
    if (callLogId.isEmpty) return;
    try {
      final token = await StorageService.getToken();
      if (token == null) return;
      await http.post(
        Uri.parse('${AppConstants.baseUrl}/calls/accept?call_log_id=$callLogId'),
        headers: {'Authorization': 'Bearer $token'},
      );
    } catch (_) {}
  }

  Future<void> _declineCall(String callLogId) async {
    if (callLogId.isEmpty) return;
    try {
      final token = await StorageService.getToken();
      if (token == null) return;
      await http.post(
        Uri.parse('${AppConstants.baseUrl}/calls/decline?call_log_id=$callLogId'),
        headers: {'Authorization': 'Bearer $token'},
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      initialRoute: AppRoutes.logo,
      // FIX: Single navigatorKey — same as RobinaApp.navigatorKey
      navigatorKey: RobinaApp.navigatorKey,
      onGenerateRoute: _generateRoute,
      builder: (context, child) => child!,
    );
  }

  Route<dynamic>? _generateRoute(RouteSettings settings) {
    Widget page;
    switch (settings.name) {
      case AppRoutes.logo:
        page = const LogoScreen();
        break;
      case AppRoutes.splash:
        page = const SplashScreen();
        break;
      case AppRoutes.onboarding:
        page = const OnboardingScreen();
        break;
      case AppRoutes.login:
        page = const LoginScreen();
        break;
      case AppRoutes.forgotPassword:
        page = const ForgotPasswordScreen();
        break;
      case AppRoutes.verifyOtp:
        final args = settings.arguments as Map<String, dynamic>?;
        page = VerifyOtpScreen(
          email: args?['email'] ?? '',
          flow: args?['flow'] ?? 'forgot',
        );
        break;
      case AppRoutes.signUpVerifyOtp:
        final args = settings.arguments as Map<String, dynamic>?;
        page = VerifyOtpScreen(
          email: args?['email'] ?? '',
          flow: args?['flow'] ?? 'signup',
          password: args?['password'] ?? '',
        );
        break;
      case AppRoutes.resetPassword:
        page = const ResetPasswordScreen();
        break;
      case AppRoutes.resetSuccess:
        page = const ResetSuccessScreen();
        break;
      case AppRoutes.signUp:
        page = const SignUpScreen();
        break;
      case AppRoutes.profileSetup:
        page = const ProfileSetupScreen();
        break;
      case AppRoutes.home:
        page = const HomeScreen();
        break;
      case AppRoutes.notifications:
        page = const NotificationsScreen();
        break;
      case AppRoutes.profileViews:
        page = const ProfileViewsScreen();
        break;
      case AppRoutes.userDetail:
        final args = settings.arguments as Map<String, dynamic>?;
        page = UserDetailScreen(
          userId: args?['user_id'] ?? args?['userId'] ?? '',
          name: args?['full_name'] ?? args?['name'] ?? 'User',
          age: args?['age'] ?? 0,
          city: args?['city'] ?? '',
          matchScore: args?['match_score'] ?? args?['matchScore'] ?? 0,
        );
        break;
      case AppRoutes.interestRequests:
        page = const InterestRequestsScreen();
        break;
      case AppRoutes.matches:
        page = const MatchesScreen();
        break;
      case AppRoutes.inbox:
        page = const InboxScreen();
        break;
      case AppRoutes.chat:
      // FIX: All chat args properly passed
        final args = settings.arguments as Map?;
        page = ChatScreen(
          name: args?['name'] ?? 'User',
          userId: args?['userId'] ?? '',
          conversationId: args?['conversationId'] ?? '',
          photoUrl: args?['photoUrl'] ?? '',
          isOnline: args?['isOnline'] == true,
          lastSeen: args?['lastSeen'] ?? '',
        );
        break;
      case AppRoutes.audioCall:
        final args = settings.arguments as Map?;
        page = AudioCallScreen(
          name: args?['name'] ?? 'User',
          userId: args?['userId'] ?? '',
          isIncoming: args?['isIncoming'] == true,
        );
        break;
      case AppRoutes.videoCall:
        final args = settings.arguments as Map?;
        page = VideoCallScreen(
          name: args?['name'] ?? 'User',
          userId: args?['userId'] ?? '',
          isIncoming: args?['isIncoming'] == true,
        );
        break;
      case AppRoutes.filter:
        page = const FilterScreen();
        break;
      case AppRoutes.myProfile:
        page = const MyProfileScreen();
        break;
      case AppRoutes.editProfile:
        page = const ProfileSetupScreen();
        break;
      case AppRoutes.premium:
        page = const PremiumScreen();
        break;
      case AppRoutes.settings:
        page = const SettingsScreen();
        break;
      case AppRoutes.blockedUsers:
        page = const BlockedUsersScreen();
        break;
      case AppRoutes.helpSupport:
        page = const Scaffold(body: Center(child: Text('Help & Support Coming Soon')));
        break;
      default:
        page = const Scaffold(
          body: Center(child: Text('Page not found')),
        );
    }
    return MaterialPageRoute(builder: (_) => page, settings: settings);
  }
}