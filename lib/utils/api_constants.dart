class ApiConstants {
  // ✅ Production — Render live URL
  static const String baseUrl = 'https://robina-fastapi.onrender.com';
  static const String wsBase = 'wss://robina-fastapi.onrender.com';

  // Auth
  static const String signup = '/auth/signup';
  static const String login = '/auth/login';
  static const String verifyOtp = '/auth/verify-otp';
  static const String resendOtp = '/auth/resend-otp';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String changePassword = '/auth/change-password';
  static const String deleteAccount = '/auth/delete-account';
  static const String me = '/auth/me';
  static const String googleSignIn = '/auth/google-signin';

  // Profile
  static const String profileMe = '/profile/me';
  static const String profileStep1 = '/profile/step/1';
  static const String profileStep2 = '/profile/step/2';
  static const String profileStep3 = '/profile/step/3';
  static const String profileStep4 = '/profile/step/4';
  static const String profileStep5 = '/profile/step/5';
  static const String profileStep6 = '/profile/step/6';
  static const String uploadPhoto = '/profile/upload-photo';
  static const String updateBasic = '/profile/update-basic';

  // Matches
  static const String matches = '/matches/';
  static const String blockUser = '/matches/block';
  static const String blockedUsers = '/matches/blocked';

  // Interests
  static const String sendInterest = '/interests/send';
  static const String respondInterest = '/interests/respond';
  static const String receivedInterests = '/interests/received';
  static const String sentInterests = '/interests/sent';
  static const String acceptedInterests = '/interests/accepted';
  static const String cancelledInterests = '/interests/cancelled';

  // Chat
  static const String conversations = '/chat/conversations';
  static const String sendMessage = '/chat/send';
  static const String sendMedia = '/chat/send-media'; // ← yeh add hua
  static const String chatWs = 'wss://robina-fastapi.onrender.com/chat/ws';

  // Notifications
  static const String notifications = '/notifications/';

  // Settings
  static const String privacySettings = '/settings/privacy';
  static const String profileViews = '/settings/profile-views';

  // Premium
  static const String premiumPlans = '/premium/plans';
  static const String subscribe = '/premium/subscribe';
  static const String mySubscription = '/premium/my-subscription';
  static const String cancelSubscription = '/premium/cancel';

  // Calls
  static const String callToken = '/calls/token';
  static const String initiateCall = '/calls/initiate';
  static const String callHistory = '/calls/history';
  static const String callAccept = '/calls/accept';
  static const String callEnd = '/calls/end';
  static const String callMarkSeen = '/calls/mark-seen';
}