import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import 'theme/app_theme.dart';
import 'utils/app_constants.dart';
import 'services/storage_service.dart';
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
import 'screens/inbox/inbox_screen.dart'; // ✅ ChatScreen bhi yahan se aata hai
import 'screens/calls/call_screens.dart';
import 'screens/filter/filter_screen.dart';
import 'screens/profile/my_profile_screen.dart';
import 'screens/premium/premium_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'providers/auth_provider.dart';
import 'providers/profile_provider.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/profile/profile_views_screen.dart';

// 🔥 Background message handler — top level zaroori hai
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("📩 Background message: ${message.messageId}");
  if (message.data['type'] == 'call') {
    await _showCallkitIncoming(message.data);
  }
}

// 📞 WhatsApp style incoming call screen
Future<void> _showCallkitIncoming(Map<String, dynamic> data) async {
  final callUuid = (data['call_log_id'] != null && data['call_log_id'].isNotEmpty)
      ? data['call_log_id']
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => CallState()),
      ],
      child: const RobinaApp(),
    ),
  );
}

class RobinaApp extends StatefulWidget {
  const RobinaApp({super.key});

  @override
  State<RobinaApp> createState() => _RobinaAppState();

  static final navigatorKey = GlobalKey<NavigatorState>();
}

class _RobinaAppState extends State<RobinaApp> {
  @override
  void initState() {
    super.initState();
    setupFCM();
    _setupCallKit();
  }

  void _setupCallKit() {
    FlutterCallkitIncoming.onEvent.listen((CallEvent? event) {
      if (event == null) return;
      switch (event.event) {
        case Event.actionCallAccept:
          final extra = event.body['extra'] ?? {};
          RobinaApp.navigatorKey.currentState?.pushNamed(
            extra['call_type'] == 'video'
                ? AppRoutes.videoCall
                : AppRoutes.audioCall,
            arguments: {
              'name': extra['caller_name'] ?? 'User',
              'userId': extra['caller_id'] ?? '',
              'channelName': extra['channel_id'] ?? '',
            },
          );
          break;
        case Event.actionCallDecline:
          final extra = event.body['extra'] ?? {};
          _declineCall(extra['call_log_id'] ?? '');
          break;
        case Event.actionCallEnded:
          print("📵 Call ended");
          break;
        case Event.actionCallTimeout:
          print("⏰ Call timeout");
          break;
        default:
          break;
      }
    });
  }

  Future<void> _declineCall(String callLogId) async {
    if (callLogId.isEmpty) return;
    try {
      final authToken = await StorageService.getToken();
      if (authToken == null) return;
      await http.post(
        Uri.parse('${AppConstants.baseUrl}/calls/decline?call_log_id=$callLogId'),
        headers: {'Authorization': 'Bearer $authToken'},
      );
      print("✅ Call declined");
    } catch (e) {
      print("❌ Decline error: $e");
    }
  }

  void setupFCM() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;

    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    print("🔔 Permission: ${settings.authorizationStatus}");

    String? token = await messaging.getToken();
    print("🔥 FCM TOKEN: $token");

    if (token != null) {
      await _saveFcmToken(token);
    }

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      print("🔄 FCM Token refreshed: $newToken");
      await _saveFcmToken(newToken);
    });

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print("📩 Foreground: ${message.notification?.title}");
      if (message.data['type'] == 'call') {
        _showCallkitIncoming(message.data);
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleNotificationTap(message.data);
    });

    RemoteMessage? initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      Future.delayed(const Duration(seconds: 1), () {
        _handleNotificationTap(initialMessage.data);
      });
    }
  }

  void _handleNotificationTap(Map<String, dynamic> data) {
    final type = data['type'];
    if (type == 'call') {
      RobinaApp.navigatorKey.currentState?.pushNamed(
        data['call_type'] == 'video'
            ? AppRoutes.videoCall
            : AppRoutes.audioCall,
        arguments: {
          'name': data['caller_name'] ?? 'User',
          'userId': data['caller_id'] ?? '',
          'channelName': data['channel_id'] ?? '',
        },
      );
    } else if (type == 'message') {
      RobinaApp.navigatorKey.currentState?.pushNamed(AppRoutes.inbox);
    } else if (type == 'interest') {
      RobinaApp.navigatorKey.currentState
          ?.pushNamed(AppRoutes.interestRequests);
    }
  }

  Future<void> _saveFcmToken(String token) async {
    try {
      final authToken = await StorageService.getToken();
      if (authToken == null || authToken.isEmpty) {
        print("⚠️ Auth token nahi mila — FCM token baad mein save hoga");
        return;
      }
      final response = await http.post(
        Uri.parse('${AppConstants.baseUrl}/notifications/save-token'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $authToken',
        },
        body: jsonEncode({'fcm_token': token}),
      );
      if (response.statusCode == 200) {
        print("✅ FCM Token saved!");
      } else {
        print("⚠️ FCM save failed: ${response.statusCode}");
      }
    } catch (e) {
      print("❌ FCM Token save error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      initialRoute: AppRoutes.logo,
      navigatorKey: RobinaApp.navigatorKey,
      onGenerateRoute: _generateRoute,
      builder: (context, child) {
        return Consumer<CallState>(
          builder: (context, callState, _) {
            return Stack(
              children: [
                child!,
                if (callState.isInCall)
                  Positioned(
                    top: MediaQuery.of(context).padding.top,
                    left: 0,
                    right: 0,
                    child: ActiveCallBanner(
                      calleeName: callState.calleeName,
                      callType: callState.callType,
                      onTap: () {
                        RobinaApp.navigatorKey.currentState?.pushNamed(
                          callState.callType == 'video'
                              ? AppRoutes.videoCall
                              : AppRoutes.audioCall,
                          arguments: {
                            'name': callState.calleeName,
                            'userId': '',
                          },
                        );
                      },
                      onEnd: () => callState.endCall(),
                    ),
                  ),
              ],
            );
          },
        );
      },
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
        final args = settings.arguments as Map?;
        page = ChatScreen(
          name: args?['name'] ?? 'User',
          userId: args?['userId'] ?? '',
        );
        break;
      case AppRoutes.audioCall:
        final args = settings.arguments as Map?;
        page = AudioCallScreen(
          calleeName: args?['name'] ?? 'User',
          calleeId: args?['userId'] ?? '',
          channelName: args?['channelName'],
        );
        break;
      case AppRoutes.videoCall:
        final args = settings.arguments as Map?;
        page = VideoCallScreen(
          calleeName: args?['name'] ?? 'User',
          calleeId: args?['userId'] ?? '',
          channelName: args?['channelName'],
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
      default:
        page = const Scaffold(
          body: Center(child: Text('Page not found')),
        );
    }
    return MaterialPageRoute(builder: (_) => page, settings: settings);
  }
}