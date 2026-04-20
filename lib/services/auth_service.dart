import '../utils/api_constants.dart';
import 'api_client.dart';
import 'storage_service.dart';

class AuthService {

  // Signup
  static Future<Map<String, dynamic>> signup({
    required String fullName,
    required String email,
    required String phone,
    required String countryCode,
    required String password,
    required String gender,
    required DateTime dateOfBirth,
  }) async {
    try {
      final dob = '${dateOfBirth.year}-${dateOfBirth.month.toString().padLeft(2, '0')}-${dateOfBirth.day.toString().padLeft(2, '0')}';
      final response = await ApiClient.post(
        ApiConstants.signup,
        data: {
          'full_name': fullName,
          'email': email,
          'phone': phone,
          'country_code': countryCode,
          'password': password,
          'gender': gender,
          'date_of_birth': dob,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Verify OTP
  static Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
    required String flow,
  }) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.verifyOtp,
        data: {
          'email': email,
          'otp': otp,
          'flow': flow,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Resend OTP
  static Future<Map<String, dynamic>> resendOtp({
    required String email,
    required String flow,
  }) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.resendOtp,
        data: {'email': email, 'flow': flow},
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Login
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    bool rememberMe = false,
  }) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.login,
        data: {
          'email': email,
          'password': password,
          'remember_me': rememberMe,
        },
      );

      final data = response.data;
      await StorageService.saveToken(data['access_token']);
      await StorageService.saveUserId(data['user_id']);
      await StorageService.saveRememberMe(rememberMe);

      return {'success': true, 'data': data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Google Sign In
  static Future<Map<String, dynamic>> googleSignIn({
    required String idToken,
  }) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.googleSignIn,
        data: {'id_token': idToken},
      );

      final data = response.data;
      await StorageService.saveToken(data['access_token']);
      await StorageService.saveUserId(data['user_id']);
      await StorageService.saveRememberMe(true);

      return {'success': true, 'data': data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Forgot Password
  static Future<Map<String, dynamic>> forgotPassword({
    required String email,
  }) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.forgotPassword,
        data: {'email': email},
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Reset Password
  static Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.resetPassword,
        data: {
          'email': email,
          'otp': otp,
          'new_password': newPassword,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Change Password
  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.changePassword,
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Logout
  static Future<void> logout() async {
    await StorageService.clearAll();
  }

  // Delete Account
  static Future<Map<String, dynamic>> deleteAccount() async {
    try {
      final response = await ApiClient.delete(ApiConstants.deleteAccount);
      await StorageService.clearAll();
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Get Me
  static Future<Map<String, dynamic>> getMe() async {
    try {
      final response = await ApiClient.get(ApiConstants.me);
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // Error handler
  static Map<String, dynamic> _handleError(dynamic e) {
    if (e.runtimeType.toString().contains('DioException')) {
      final response = (e as dynamic).response;
      if (response != null) {
        final data = response.data;
        String detail = 'Something went wrong';
        if (data is Map) {
          detail = data['detail']?.toString() ?? 'Something went wrong';
        } else if (data is List && data.isNotEmpty) {
          detail = data[0]['msg']?.toString() ?? 'Something went wrong';
        } else if (data is String) {
          detail = data;
        }
        return {'success': false, 'message': detail};
      }
    }
    return {'success': false, 'message': 'Network error. Check connection.'};
  }
}