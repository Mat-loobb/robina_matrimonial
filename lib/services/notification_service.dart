import '../utils/api_constants.dart';
import 'api_client.dart';

class NotificationService {

  static Future<Map<String, dynamic>> getNotifications() async {
    try {
      final response = await ApiClient.get(ApiConstants.notifications);
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> markRead(String notifId) async {
    try {
      final response = await ApiClient.put('${ApiConstants.notifications}$notifId/read');
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> markAllRead() async {
    try {
      final response = await ApiClient.put('${ApiConstants.notifications}read-all');
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> deleteNotification(String notifId) async {
    try {
      final response = await ApiClient.delete('${ApiConstants.notifications}$notifId');
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  static Future<Map<String, dynamic>> clearAll() async {
    try {
      final response = await ApiClient.delete('${ApiConstants.notifications}clear-all');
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