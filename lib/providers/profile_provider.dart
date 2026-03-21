import 'package:flutter/material.dart';
import '../services/profile_service.dart';
import '../services/match_service.dart';

class ProfileProvider extends ChangeNotifier {
  Map<String, dynamic>? _myProfile;
  List<dynamic> _matches = [];
  bool _isLoading = false;
  String? _error;

  Map<String, dynamic>? get myProfile => _myProfile;
  List<dynamic> get matches => _matches;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadMyProfile() async {
    _isLoading = true;
    notifyListeners();

    final result = await ProfileService.getMyProfile();
    if (result['success']) {
      _myProfile = result['data'];
      _error = null;
    } else {
      _error = result['message'];
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadMatches({String? city}) async {
    _isLoading = true;
    notifyListeners();

    final result = await MatchService.getMatches(city: city);
    if (result['success']) {
      _matches = result['data']['profiles'] ?? [];
      _error = null;
    } else {
      _error = result['message'];
    }

    _isLoading = false;
    notifyListeners();
  }

  void updateProfile(Map<String, dynamic> data) {
    _myProfile = {...?_myProfile, ...data};
    notifyListeners();
  }

  void clearProfile() {
    _myProfile = null;
    _matches = [];
    notifyListeners();
  }
}