import 'dart:io';
import 'package:dio/dio.dart';
import '../utils/api_constants.dart';
import 'api_client.dart';
import 'storage_service.dart';

class ChatService {

  // ✅ Get all conversations
  static Future<Map<String, dynamic>> getConversations() async {
    try {
      final response = await ApiClient.get(ApiConstants.conversations);

      final data = response.data;
      if (data is List) {
        return {'success': true, 'data': data};
      } else if (data is Map && data['conversations'] != null) {
        return {'success': true, 'data': data['conversations']};
      } else if (data is Map && data['data'] != null) {
        return {'success': true, 'data': data['data']};
      } else {
        return {'success': true, 'data': []};
      }
    } catch (e) {
      return _handleError(e);
    }
  }

  // ✅ Get messages by conversationId
  static Future<Map<String, dynamic>> getMessages(
      String conversationId, {
        int page = 1,
      }) async {
    try {
      final response = await ApiClient.get(
        '/chat/messages/$conversationId',
        params: {'page': page, 'limit': 50},
      );

      final data = response.data;
      if (data is List) {
        return {'success': true, 'data': data};
      } else if (data is Map && data['messages'] != null) {
        return {'success': true, 'data': data['messages']};
      } else if (data is Map && data['data'] != null) {
        return {'success': true, 'data': data['data']};
      } else {
        return {'success': true, 'data': []};
      }
    } catch (e) {
      return _handleError(e);
    }
  }

  // ✅ Send message via REST
  static Future<Map<String, dynamic>> sendMessage({
    required String receiverId,
    required String content,
  }) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.sendMessage,
        data: {
          'receiver_id': receiverId,
          'content': content,
        },
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // ✅ Send media message (image / video)
  static Future<Map<String, dynamic>> sendMediaMessage({
    required String receiverId,
    required String filePath,
    required String mediaType,
  }) async {
    try {
      final file = File(filePath);
      final fileName = filePath.split('/').last;

      final formData = FormData.fromMap({
        'receiver_id': receiverId,
        'media_type': mediaType,
        'file': await MultipartFile.fromFile(
          file.path,
          filename: fileName,
        ),
      });

      final response = await ApiClient.post(
        '/chat/send-media',
        data: formData,
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // ✅ Delete conversation
  static Future<Map<String, dynamic>> deleteConversation(
      String conversationId,
      ) async {
    try {
      final response = await ApiClient.delete(
        '/chat/conversations/$conversationId',
      );
      return {'success': true, 'data': response.data};
    } catch (e) {
      return _handleError(e);
    }
  }

  // ✅ Find existing conversation by userId
  static Future<String?> findConversationId(String otherUserId) async {
    try {
      final result = await getConversations();
      if (!result['success']) return null;

      final list = List<Map<String, dynamic>>.from(result['data'] ?? []);

      final found = list.firstWhere(
            (c) => c['other_user_id'] == otherUserId,
        orElse: () => {},
      );

      if (found.isNotEmpty) return found['id'];
      return null;
    } catch (_) {
      return null;
    }
  }

  // ✅ WebSocket URL with token
  static Future<String> getWsUrl() async {
    final token = await StorageService.getToken();
    return '${ApiConstants.chatWs}/$token';
  }

  static Map<String, dynamic> _handleError(dynamic e) {
    try {
      final response = (e as dynamic).response;
      if (response != null) {
        final detail = response.data['detail'] ?? 'Something went wrong';
        return {'success': false, 'message': detail};
      }
    } catch (_) {}
    return {
      'success': false,
      'message': 'Network error. Check connection.'
    };
  }
}