import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';
import '../utils/app_constants.dart';

class AuthProvider extends ChangeNotifier {
  bool _isLoggedIn = false;
  bool _isLoading = false;
  String? _userId;
  String? _fullName;
  bool _isVerified = false;
  bool _profileComplete = false;
  String? _error;

  bool get isLoggedIn => _isLoggedIn;
  bool get isLoading => _isLoading;
  String? get userId => _userId;
  String? get fullName => _fullName;
  bool get isVerified => _isVerified;
  bool get profileComplete => _profileComplete;
  String? get error => _error;

  // ─── FCM Token Backend Mein Save Karo ────────────────────
  Future<void> saveFcmToken() async {
    try {
      final authToken = await StorageService.getToken();
      if (authToken == null || authToken.isEmpty) return;

      final fcmToken = await FirebaseMessaging.instance.getToken();
      if (fcmToken == null) return;

      final response = await http.post(
        Uri.parse('${AppConstants.baseUrl}/notifications/save-token'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $authToken',
        },
        body: jsonEncode({'fcm_token': fcmToken}),
      );

      if (response.statusCode == 200) {
        print("✅ FCM Token saved after login!");
      } else {
        print("⚠️ FCM save failed: ${response.statusCode}");
      }
    } catch (e) {
      print("❌ FCM Token save error: $e");
    }
  }

  // ─── App Start Par Login Check Karo ──────────────────────
  Future<void> checkLoginStatus() async {
    _isLoading = true;
    notifyListeners();

    final loggedIn = await StorageService.isLoggedIn();
    if (loggedIn) {
      final result = await AuthService.getMe();
      if (result['success']) {
        final data = result['data'];
        _isLoggedIn = true;
        _userId = data['id'];
        _fullName = data['full_name'];
        _isVerified = data['is_verified'];
        _profileComplete = data['profile_complete'];

        await saveFcmToken();
      } else {
        await StorageService.clearAll();
        _isLoggedIn = false;
      }
    } else {
      _isLoggedIn = false;
    }

    _isLoading = false;
    notifyListeners();
  }

  // ─── Login ────────────────────────────────────────────────
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    final result = await AuthService.login(
      email: email,
      password: password,
      rememberMe: rememberMe,
    );

    if (result['success']) {
      final data = result['data'];
      _isLoggedIn = true;
      _userId = data['user_id'];
      _fullName = data['full_name'];
      _isVerified = data['is_verified'];
      _profileComplete = data['profile_complete'];

      await saveFcmToken();
    } else {
      _error = result['message'];
    }

    _isLoading = false;
    notifyListeners();
    return result;
  }

  // ─── Google Sign In ───────────────────────────────────────
  Future<Map<String, dynamic>> signInWithGoogle() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Google Sign In
      final GoogleSignIn googleSignIn = GoogleSignIn();
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        _isLoading = false;
        notifyListeners();
        return {'success': false, 'message': 'Google sign in cancelled'};
      }

      final GoogleSignInAuthentication googleAuth =
      await googleUser.authentication;

      // Firebase credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential =
      await FirebaseAuth.instance.signInWithCredential(credential);
      final String? firebaseIdToken =
      await userCredential.user?.getIdToken();

      if (firebaseIdToken == null) {
        _isLoading = false;
        notifyListeners();
        return {'success': false, 'message': 'Token error'};
      }

      // Backend ko bhejo
      final result = await AuthService.googleSignIn(idToken: firebaseIdToken);
      print("🔍 Google signin result: $result");

      if (result['success']) {
        final data = result['data'];
        print("🔍 Data from backend: $data");
        _isLoggedIn = true;
        _userId = data['user_id']?.toString();
        _fullName = data['full_name']?.toString();
        _isVerified = data['is_verified'] ?? true;
        _profileComplete = data['profile_complete'] ?? false;
        await saveFcmToken();
      } else {
        _error = result['message'];
      }

      _isLoading = false;
      notifyListeners();
      return result;
    } catch (e, stackTrace) {
      print("❌ Google Sign In Error: $e");
      print("❌ Stack Trace: $stackTrace");
      _isLoading = false;
      _error = e.toString();
      notifyListeners();
      return {'success': false, 'message': e.toString()};
    }
  }

  // ─── Logout ───────────────────────────────────────────────
  Future<void> logout() async {
    await _clearFcmToken();
    await AuthService.logout();

    // Google Sign Out bhi karo
    final GoogleSignIn googleSignIn = GoogleSignIn();
    await googleSignIn.signOut();

    _isLoggedIn = false;
    _userId = null;
    _fullName = null;
    _isVerified = false;
    _profileComplete = false;
    notifyListeners();
  }

  // ─── Logout par FCM Token Clear Karo ─────────────────────
  Future<void> _clearFcmToken() async {
    try {
      final authToken = await StorageService.getToken();
      if (authToken == null) return;

      await http.post(
        Uri.parse('${AppConstants.baseUrl}/notifications/save-token'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $authToken',
        },
        body: jsonEncode({'fcm_token': ''}),
      );
      print("✅ FCM Token cleared on logout");
    } catch (e) {
      print("❌ FCM clear error: $e");
    }
  }

  // ─── Helpers ──────────────────────────────────────────────
  void setProfileComplete(bool value) {
    _profileComplete = value;
    notifyListeners();
  }

  void setVerified(bool value) {
    _isVerified = value;
    notifyListeners();
  }
}