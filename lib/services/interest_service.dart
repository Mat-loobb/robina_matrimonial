import '../utils/api_constants.dart';
import 'api_client.dart';

class InterestService {

  static Future<Map<String, dynamic>> sendInterest(String receiverId) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.sendInterest,
        data: {'receiver_id': receiverId},
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> respondInterest({
    required String interestId,
    required String action,
  }) async {
    try {
      final response = await ApiClient.put(
        ApiConstants.respondInterest,
        data: {
          'interest_id': interestId,
          'action': action,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> getReceived() async {
    try {
      final response = await ApiClient.get(ApiConstants.receivedInterests);
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> getSent() async {
    try {
      final response = await ApiClient.get(ApiConstants.sentInterests);
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> getAccepted() async {
    try {
      final response = await ApiClient.get(ApiConstants.acceptedInterests);
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> getCancelled() async {
    try {
      final response = await ApiClient.get(ApiConstants.cancelledInterests);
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