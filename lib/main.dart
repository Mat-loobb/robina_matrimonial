import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'utils/app_constants.dart';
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
import 'screens/calls/call_screens.dart';
import 'screens/filter/filter_screen.dart';
import 'screens/profile/my_profile_screen.dart';
import 'screens/premium/premium_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'providers/auth_provider.dart';
import 'providers/profile_provider.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/profile/profile_views_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light));
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        // ✅ Global call state
        ChangeNotifierProvider(create: (_) => CallState()),
      ],
      child: const RobinaApp(),
    ),
  );
}

class RobinaApp extends StatelessWidget {
  const RobinaApp({super.key});

  // ✅ Global navigator key
  static final navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      initialRoute: AppRoutes.logo,
      navigatorKey: RobinaApp.navigatorKey,
      onGenerateRoute: _generateRoute,
      // ✅ Global overlay for active call banner
      builder: (context, child) {
        return Consumer<CallState>(
          builder: (context, callState, _) {
            return Stack(
              children: [
                child!,
                if (callState.isInCall)
                  Positioned(
                    top: MediaQuery.of(context).padding.top,
                    left: 0, right: 0,
                    child: ActiveCallBanner(
                      calleeName: callState.calleeName,
                      callType: callState.callType,
                      onTap: () {
                        // ✅ navigatorKey se navigate karo
                        RobinaApp.navigatorKey.currentState?.pushNamed(
                          callState.callType == 'video' ? AppRoutes.videoCall : AppRoutes.audioCall,
                          arguments: {'name': callState.calleeName, 'userId': ''},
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

      case AppRoutes.verifyOtp:
        final args = settings.arguments as Map<String, dynamic>? ?? {};
        page = VerifyOtpScreen(email: args['email'] ?? '', flow: args['flow'] ?? 'forgot', password: args['password'] ?? '');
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

      case AppRoutes.signUpVerifyOtp:
        final args = settings.arguments as Map<String, dynamic>? ?? {};
        page = VerifyOtpScreen(email: args['email'] ?? '', flow: 'signup', password: args['password'] ?? '');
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
        final args = settings.arguments;
        Map<String, dynamic> profileData = {};
        if (args is Map<String, dynamic>) profileData = args;
        page = UserDetailScreen(
          userId: profileData['user_id'] ?? '',
          name: profileData['full_name'] ?? 'User',
          age: profileData['age'] ?? 0,
          city: profileData['city'] ?? '',
          matchScore: profileData['match_score'] ?? 0,
        );
        break;

      case AppRoutes.interestRequests:
        page = const InterestRequestsScreen();
        break;

      case AppRoutes.inbox:
        page = const InboxScreen();
        break;

      case AppRoutes.chat:
        final args = settings.arguments;
        String chatName = 'User', chatUserId = '', chatConvId = '';
        if (args is Map) {
          chatName = args['name'] ?? chatName;
          chatUserId = args['userId']?.toString() ?? chatUserId;
          chatConvId = args['conversationId']?.toString() ?? chatConvId;
        }
        page = ChatScreen(name: chatName, userId: chatUserId, conversationId: chatConvId);
        break;

      case AppRoutes.audioCall:
        final args = settings.arguments;
        String audioName = 'User', audioUserId = '';
        String? audioChannel;
        if (args is Map) {
          audioName = args['name'] ?? audioName;
          audioUserId = args['userId']?.toString() ?? '';
          audioChannel = args['channelName']?.toString();
        } else if (args is String) {
          audioName = args;
        }
        page = AudioCallScreen(calleeName: audioName, calleeId: audioUserId, channelName: audioChannel);
        break;

      case AppRoutes.videoCall:
        final args = settings.arguments;
        String videoName = 'User', videoUserId = '';
        String? videoChannel;
        if (args is Map) {
          videoName = args['name'] ?? videoName;
          videoUserId = args['userId']?.toString() ?? '';
          videoChannel = args['channelName']?.toString();
        } else if (args is String) {
          videoName = args;
        }
        page = VideoCallScreen(calleeName: videoName, calleeId: videoUserId, channelName: videoChannel);
        break;

      case AppRoutes.matches:
        page = const MatchesScreen();
        break;

      case AppRoutes.filter:
        page = const FilterScreen();
        break;

      case AppRoutes.myProfile:
        page = const MyProfileScreen();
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

      case AppRoutes.changePassword:
        page = const ChangePasswordScreen();
        break;

      case AppRoutes.privacyPolicy:
        page = const PrivacyPolicyScreen();
        break;

      case AppRoutes.helpSupport:
        page = const HelpSupportScreen();
        break;

      default:
        page = const Scaffold(body: Center(child: Text('Page not found')));
    }

    return MaterialPageRoute(builder: (_) => page, settings: settings);
  }
}