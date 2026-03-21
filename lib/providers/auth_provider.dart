import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';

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

  // Check login status on app start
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

  // Login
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
    } else {
      _error = result['message'];
    }

    _isLoading = false;
    notifyListeners();
    return result;
  }

  // Logout
  Future<void> logout() async {
    await AuthService.logout();
    _isLoggedIn = false;
    _userId = null;
    _fullName = null;
    _isVerified = false;
    _profileComplete = false;
    notifyListeners();
  }

  // Set profile complete
  void setProfileComplete(bool value) {
    _profileComplete = value;
    notifyListeners();
  }

  void setVerified(bool value) {
    _isVerified = value;
    notifyListeners();
  }
}