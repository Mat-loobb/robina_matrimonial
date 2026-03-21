import 'package:dio/dio.dart';
import 'dart:io';
import '../utils/api_constants.dart';
import 'api_client.dart';

class ProfileService {

  static Future<Map<String, dynamic>> getMyProfile() async {
    try {
      final response = await ApiClient.get(ApiConstants.profileMe);
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> saveStep1({
    String? dateOfBirth,
    int? heightCm,
    int? weightKg,
    String? maritalStatus,
    String? caste,
    String? motherTongue,
  }) async {
    try {
      final response = await ApiClient.put(
        ApiConstants.profileStep1,
        data: {
          'date_of_birth': dateOfBirth,
          'height_cm': heightCm,
          'weight_kg': weightKg,
          'marital_status': maritalStatus,
          'caste': caste,
          'mother_tongue': motherTongue,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> saveStep2({
    String? houseOwnership,
    String? houseSize,
    String? country,
    String? city,
  }) async {
    try {
      final response = await ApiClient.put(
        ApiConstants.profileStep2,
        data: {
          'house_ownership': houseOwnership,
          'house_size': houseSize,
          'country': country,
          'city': city,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> saveStep3({
    String? sect,
    String? familyStatus,
    String? familyValues,
    String? siblingsCount,
  }) async {
    try {
      final response = await ApiClient.put(
        ApiConstants.profileStep3,
        data: {
          'sect': sect,
          'family_status': familyStatus,
          'family_values': familyValues,
          'siblings_count': siblingsCount,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> saveStep4({
    String? education,
    String? institutionName,
    String? profession,
    String? employmentStatus,
    String? annualIncome,
  }) async {
    try {
      final response = await ApiClient.put(
        ApiConstants.profileStep4,
        data: {
          'education': education,
          'institution_name': institutionName,
          'profession': profession,
          'employment_status': employmentStatus,
          'annual_income': annualIncome,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> saveStep5({
    String? dietaryPreference,
    String? exerciseHabits,
    String? smoking,
    String? livingStyle,
  }) async {
    try {
      final response = await ApiClient.put(
        ApiConstants.profileStep5,
        data: {
          'dietary_preference': dietaryPreference,
          'exercise_habits': exerciseHabits,
          'smoking': smoking,
          'living_style': livingStyle,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> uploadPhoto(File imageFile) async {
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          imageFile.path,
          filename: 'profile_photo.jpg',
        ),
      });
      final response = await ApiClient.uploadFile(
        ApiConstants.uploadPhoto,
        formData,
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> saveStep6({
    int? prefAgeMin,
    int? prefAgeMax,
    List<String>? prefCaste,
    String? prefEducation,
    String? prefCity,
    String? prefMaritalStatus,
    String? prefFamilyStatus,
  }) async {
    try {
      final response = await ApiClient.put(
        ApiConstants.profileStep6,
        data: {
          'pref_age_min': prefAgeMin ?? 18,
          'pref_age_max': prefAgeMax ?? 35,
          'pref_caste': prefCaste ?? [],
          'pref_education': prefEducation,
          'pref_city': prefCity,
          'pref_marital_status': prefMaritalStatus,
          'pref_family_status': prefFamilyStatus,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> getUserProfile(String userId) async {
    try {
      final response = await ApiClient.get('/profile/$userId');
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> updateBasicInfo(String fullName) async {
    try {
      final response = await ApiClient.put(
        ApiConstants.updateBasic,
        data: {'full_name': fullName},
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Map<String, dynamic> _handleError(dynamic e) {
    try {
      final response = (e as dynamic).response;
      if (response != null) {
        final detail = response.data['detail'] ?? 'Something went wrong';
        return {'success': false, 'message': detail};
      }
    } catch (_) {}
    return {'success': false, 'message': 'Network error. Check connection.'};
  }
}