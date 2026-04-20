import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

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
import 'screens/filter/filter_screen.dart';
import 'screens/profile/my_profile_screen.dart';
import 'screens/premium/premium_screen.dart';
import 'screens/settings/settings_screen.dart' hide HelpSupportScreen, PrivacyPolicyScreen;
import 'providers/auth_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/chat_provider.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/profile/profile_views_screen.dart';
import 'screens/social/social_provider.dart';
import 'screens/social/social_profile_screen.dart';
import 'screens/settings/privacy_policy_screen.dart';
import 'screens/settings/help_support_screen.dart';

final FlutterLocalNotificationsPlugin _localNotif =
FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    final lib = details.library ?? '';
    final msg = details.exceptionAsString();
    if (lib == 'image resource service' ||
        msg.contains('HttpException') ||
        msg.contains('statusCode: 404') ||
        msg.contains('statusCode: 502') ||
        msg.contains('statusCode: 503')) {
      return;
    }
    originalOnError?.call(details);
  };

  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  const iosInit = DarwinInitializationSettings();
  await _localNotif.initialize(
    const InitializationSettings(android: androidInit, iOS: iosInit),
    onDidReceiveNotificationResponse: (details) {
      if (details.payload != null) {
        try {
          final data = jsonDecode(details.payload!);
          _handleNotificationTap(data);
        } catch (_) {}
      }
    },
  );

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
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
  ));

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => SocialProvider()),
      ],
      child: const RobinaApp(),
    ),
  );
}

void _handleNotificationTap(Map<String, dynamic> data) {
  final nav = RobinaApp.navigatorKey.currentState;
  if (nav == null) return;
  final type = data['type'];
  switch (type) {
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

Future<void> _showLocalNotification(RemoteMessage message) async {
  final notif = message.notification;
  String title = notif?.title ?? '';
  String body = notif?.body ?? '';

  if (title.isEmpty) title = message.data['title'] ?? 'New Notification';
  if (body.isEmpty)
    body = message.data['body'] ?? message.data['content'] ?? '';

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

class RobinaApp extends StatefulWidget {
  const RobinaApp({super.key});

  static final GlobalKey<NavigatorState> navigatorKey =
  GlobalKey<NavigatorState>();

  @override
  State<RobinaApp> createState() => _RobinaAppState();
}

class _RobinaAppState extends State<RobinaApp> with WidgetsBindingObserver {

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ApiClient.navigatorKey = RobinaApp.navigatorKey;

    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      _setupFCM();
    });

    Future.delayed(const Duration(milliseconds: 1500), () async {
      if (!mounted) return;
      final token = await StorageService.getToken();
      if (token != null && token.isNotEmpty && mounted) {
        Provider.of<ChatProvider>(context, listen: false).connectWs();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cp = Provider.of<ChatProvider>(context, listen: false);

    if (state == AppLifecycleState.resumed) {
      // ✅ App foreground → reconnect
      debugPrint('📱 App resumed → reconnecting WS');
      cp.connectWs();
    } else if (state == AppLifecycleState.detached) {
      // ✅ Sirf app completely close hone pe disconnect
      // paused/inactive ignore — keyboard, notifications etc se offline na ho
      debugPrint('📱 App detached → disconnecting WS');
      cp.disconnectWs();
    }
    // ✅ paused aur inactive bilkul ignore — online status disturb na ho
  }

  void _setupFCM() async {
    final messaging = FirebaseMessaging.instance;

    await messaging.requestPermission(alert: true, badge: true, sound: true);

    final token = await messaging.getToken();
    if (token != null) await _saveFcmToken(token);

    messaging.onTokenRefresh.listen((t) => _saveFcmToken(t));

    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      final type = message.data['type'];
      if (type == 'message') {
        final cid = message.data['conversation_id'];
        final cp = context.read<ChatProvider>();
        if (cp.activeConversationId.isNotEmpty &&
            cp.activeConversationId == cid) {
          return;
        }
      }
      await _showLocalNotification(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handleNotificationTap(message.data);
    });

    final initial = await messaging.getInitialMessage();
    if (initial != null) {
      Future.delayed(const Duration(seconds: 1), () {
        _handleNotificationTap(initial.data);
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      initialRoute: AppRoutes.logo,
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
        final args = settings.arguments as Map?;
        page = ChatScreen(
          name: args?['name'] ?? 'User',
          userId: args?['userId'] ?? '',
          conversationId: args?['conversationId'] ?? '',
          photoUrl: args?['photoUrl'] ?? '',
          isOnline: args?['isOnline'] == true,
          lastSeen: args?['lastSeen'] ?? '',
          userCode: args?['userCode'] ?? '',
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
        page = const HelpSupportScreen();
        break;
      case AppRoutes.privacyPolicy:
        page = const PrivacyPolicyScreen();
        break;
      case AppRoutes.socialProfile:
        final args = settings.arguments as Map<String, dynamic>?;
        page = SocialProfileScreen(
          userId: args?['userId'] ?? '',
          isSelf: args?['isSelf'] == true,
        );
        break;
      default:
        page = const Scaffold(
          body: Center(child: Text('Page not found')),
        );
    }
    return MaterialPageRoute(builder: (_) => page, settings: settings);
  }
}