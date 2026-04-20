import 'dart:io';
import 'package:flutter/material.dart';
import 'post_model.dart';
import 'social_service.dart';

class SocialProvider extends ChangeNotifier {
  List<PostModel> _posts = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  int _page = 1;
  bool _hasMore = true;
  String? _myUserId;

  List<PostModel> get posts => _posts;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;

  void setMyUserId(String id) {
    _myUserId = id;
  }

  // ── Load Feed ────────────────────────────────────────────────────────────────
  Future<void> loadFeed() async {
    if (_isLoading) return;
    _isLoading = true;
    _page = 1;
    _hasMore = true;
    notifyListeners();

    final result = await SocialService.getFeed(page: 1);
    _posts = result;
    _isLoading = false;
    _hasMore = result.length >= 20;
    notifyListeners();
  }

  // ── Load More (pagination) ──────────────────────────────────────────────────
  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    _isLoadingMore = true;
    notifyListeners();

    _page++;
    final result = await SocialService.getFeed(page: _page);
    if (result.isEmpty) {
      _hasMore = false;
    } else {
      _posts.addAll(result);
      _hasMore = result.length >= 20;
    }
    _isLoadingMore = false;
    notifyListeners();
  }

  // ── Toggle Like ──────────────────────────────────────────────────────────────
  Future<void> toggleLike(String postId) async {
    final idx = _posts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;

    // Optimistic update
    final post = _posts[idx];
    _posts[idx] = post.copyWith(
      isLiked: !post.isLiked,
      likeCount: post.isLiked ? post.likeCount - 1 : post.likeCount + 1,
    );
    notifyListeners();

    // API call
    final result = await SocialService.toggleLike(postId);
    if (result != null) {
      _posts[idx] = _posts[idx].copyWith(
        isLiked: result['liked'],
        likeCount: result['like_count'],
      );
      notifyListeners();
    }
  }

  // ── Add Comment ──────────────────────────────────────────────────────────────
  Future<CommentModel?> addComment(String postId, String text,
      {String? parentId}) async {
    final comment =
    await SocialService.addComment(postId, text, parentId: parentId);
    if (comment != null) {
      final idx = _posts.indexWhere((p) => p.id == postId);
      if (idx != -1) {
        final post = _posts[idx];
        final updated = List<CommentModel>.from(post.previewComments)
          ..insert(0, comment);
        _posts[idx] = post.copyWith(
          commentCount: post.commentCount + 1,
          previewComments: updated.take(2).toList(),
        );
        notifyListeners();
      }
    }
    return comment;
  }

  // ── Add Post ─────────────────────────────────────────────────────────────────
  Future<bool> createPost({
    String? text,
    String mediaType = 'text',
    File? file,
  }) async {
    final post = await SocialService.createPost(
      text: text,
      mediaType: mediaType,
      file: file,
    );
    if (post != null) {
      _posts.insert(0, post);
      notifyListeners();
      return true;
    }
    return false;
  }

  // ── Delete Post ──────────────────────────────────────────────────────────────
  Future<bool> deletePost(String postId) async {
    final success = await SocialService.deletePost(postId);
    if (success) {
      _posts.removeWhere((p) => p.id == postId);
      notifyListeners();
    }
    return success;
  }
}