import '../utils/api_constants.dart';
import 'api_client.dart';

class MatchService {

  static Future<Map<String, dynamic>> getMatches({
    String? city,
    int? minAge,
    int? maxAge,
    String? caste,
    String? education,
    String? maritalStatus,
    int? minHeight,
    int? maxHeight,
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final params = <String, dynamic>{
        'page': page,
        'limit': limit,
      };
      if (city != null && city.isNotEmpty) params['city'] = city;
      if (minAge != null) params['min_age'] = minAge;
      if (maxAge != null) params['max_age'] = maxAge;
      if (caste != null && caste.isNotEmpty) params['caste'] = caste;
      if (education != null && education.isNotEmpty) params['education'] = education;
      if (maritalStatus != null && maritalStatus.isNotEmpty) params['marital_status'] = maritalStatus;
      if (minHeight != null) params['min_height'] = minHeight;
      if (maxHeight != null) params['max_height'] = maxHeight;

      final response = await ApiClient.get(
        ApiConstants.matches,
        params: params,
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> blockUser(String userId) async {
    try {
      final response = await ApiClient.post(
        '${ApiConstants.blockUser}/$userId',
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> getBlockedUsers() async {
    try {
      final response = await ApiClient.get(ApiConstants.blockedUsers);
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