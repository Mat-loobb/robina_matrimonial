import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageService {
  static const _storage = FlutterSecureStorage(
    // Android: encrypted SharedPreferences
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _tokenKey        = 'access_token';
  static const _userIdKey       = 'user_id';
  static const _rememberMeKey   = 'remember_me';
  static const _rememberEmailKey = 'remember_email';
  static const _loginTimeKey    = 'login_time';      // epoch ms
  static const _sessionDaysKey  = 'session_days';    // 1 or 30

  // ─── Token ────────────────────────────────────────────────
  static Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
    // Save login timestamp for session check
    await _storage.write(
      key: _loginTimeKey,
      value: DateTime.now().millisecondsSinceEpoch.toString(),
    );
  }

  static Future<String?> getToken() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) return null;

    // Check session expiry based on rememberMe
    final isExpired = await _isSessionExpired();
    if (isExpired) {
      await clearAll();
      return null;
    }
    return token;
  }

  static Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  // ─── Session Expiry ───────────────────────────────────────
  // rememberMe = true  → 30 days session
  // rememberMe = false → 1 day session (close app = logout)
  static Future<bool> _isSessionExpired() async {
    try {
      final loginTimeStr = await _storage.read(key: _loginTimeKey);
      final sessionDaysStr = await _storage.read(key: _sessionDaysKey);
      if (loginTimeStr == null) return false; // old sessions — let pass

      final loginTime = int.tryParse(loginTimeStr) ?? 0;
      final sessionDays = int.tryParse(sessionDaysStr ?? '1') ?? 1;
      final expiryMs = loginTime + (sessionDays * 24 * 60 * 60 * 1000);
      return DateTime.now().millisecondsSinceEpoch > expiryMs;
    } catch (_) {
      return false;
    }
  }

  // ─── User ID ──────────────────────────────────────────────
  static Future<void> saveUserId(String userId) async {
    await _storage.write(key: _userIdKey, value: userId);
  }

  static Future<String?> getUserId() async {
    return await _storage.read(key: _userIdKey);
  }

  // ─── Remember Me ──────────────────────────────────────────
  static Future<void> saveRememberMe(bool value, {String email = ''}) async {
    await _storage.write(key: _rememberMeKey, value: value.toString());
    // Session duration: 30 days if remember me, else 1 day
    await _storage.write(key: _sessionDaysKey, value: value ? '30' : '1');
    if (value && email.isNotEmpty) {
      await _storage.write(key: _rememberEmailKey, value: email);
    } else {
      await _storage.delete(key: _rememberEmailKey);
    }
  }

  static Future<bool> getRememberMe() async {
    final val = await _storage.read(key: _rememberMeKey);
    return val == 'true';
  }

  // Remember me email — auto-fill on login screen
  static Future<String?> getRememberedEmail() async {
    final rememberMe = await getRememberMe();
    if (!rememberMe) return null;
    return await _storage.read(key: _rememberEmailKey);
  }

  // ─── Check Logged In ──────────────────────────────────────
  static Future<bool> isLoggedIn() async {
    // getToken() already checks expiry
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  // ─── Clear All ────────────────────────────────────────────
  static Future<void> clearAll() async {
    await _storage.deleteAll();
  }

  // Clear session but keep remembered email
  static Future<void> clearSession() async {
    final rememberedEmail = await getRememberedEmail();
    final rememberMe = await getRememberMe();
    await _storage.deleteAll();
    // Restore remember me preferences
    if (rememberMe && rememberedEmail != null) {
      await _storage.write(key: _rememberMeKey, value: 'true');
      await _storage.write(key: _rememberEmailKey, value: rememberedEmail);
    }
  }
}