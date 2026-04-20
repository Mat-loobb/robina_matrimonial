import 'dart:io';
import 'package:dio/dio.dart';
import '../../services/api_client.dart';
import 'post_model.dart';

class SocialService {
  // ── FEED ────────────────────────────────────────────────────────────────────
  static Future<List<PostModel>> getFeed({int page = 1}) async {
    try {
      final r = await ApiClient.get('/social/feed?page=$page&limit=20');
      final list = r.data as List<dynamic>? ?? [];
      return list.map((p) => PostModel.fromJson(p)).toList();
    } catch (e) {
      return [];
    }
  }

  // ── CREATE POST ─────────────────────────────────────────────────────────────
  static Future<PostModel?> createPost({
    String? text,
    String mediaType = 'text',
    File? file,
  }) async {
    try {
      final formData = FormData.fromMap({
        if (text != null && text.isNotEmpty) 'text': text,
        'media_type': mediaType,
        if (file != null)
          'file': await MultipartFile.fromFile(
            file.path,
            filename: file.path.split('/').last,
          ),
      });

      final r = await ApiClient.uploadFile('/social/posts', formData);
      if (r.data != null) return PostModel.fromJson(r.data);
      return null;
    } catch (e) {
      return null;
    }
  }

  // ── DELETE POST ─────────────────────────────────────────────────────────────
  static Future<bool> deletePost(String postId) async {
    try {
      await ApiClient.delete('/social/posts/$postId');
      return true;
    } catch (e) {
      return false;
    }
  }

  // ── TOGGLE LIKE ─────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>?> toggleLike(String postId) async {
    try {
      final r = await ApiClient.post('/social/posts/$postId/like');
      return r.data;
    } catch (e) {
      return null;
    }
  }

  // ── GET COMMENTS ────────────────────────────────────────────────────────────
  static Future<List<CommentModel>> getComments(String postId) async {
    try {
      final r = await ApiClient.get('/social/posts/$postId/comments');
      final list = r.data as List<dynamic>? ?? [];
      return list.map((c) => CommentModel.fromJson(c)).toList();
    } catch (e) {
      return [];
    }
  }

  // ── ADD COMMENT ─────────────────────────────────────────────────────────────
  static Future<CommentModel?> addComment(
      String postId, String text, {String? parentId}) async {
    try {
      final r = await ApiClient.post('/social/posts/$postId/comments', data: {
        'text': text,
        if (parentId != null) 'parent_id': parentId,
      });
      if (r.data != null) return CommentModel.fromJson(r.data);
      return null;
    } catch (e) {
      return null;
    }
  }

  // ── TOGGLE COMMENT LIKE ─────────────────────────────────────────────────────
  static Future<Map<String, dynamic>?> toggleCommentLike(
      String commentId) async {
    try {
      final r = await ApiClient.post('/social/comments/$commentId/like');
      return r.data;
    } catch (e) {
      return null;
    }
  }

  // ── SOCIAL PROFILE ──────────────────────────────────────────────────────────
  static Future<SocialProfileModel?> getSocialProfile(String userId) async {
    try {
      final r = await ApiClient.get('/social/profile/$userId');
      if (r.data != null) return SocialProfileModel.fromJson(r.data);
      return null;
    } catch (e) {
      return null;
    }
  }
}