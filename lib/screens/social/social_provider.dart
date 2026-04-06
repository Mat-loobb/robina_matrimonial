import 'package:flutter/material.dart';
import 'post_model.dart';
import 'social_service.dart';

class SocialProvider extends ChangeNotifier {
  List<PostModel> _posts = [];
  bool _isLoading = false;

  List<PostModel> get posts => _posts;
  bool get isLoading => _isLoading;

  void loadFeed() {
    _isLoading = true;
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 600), () {
      _posts = SocialService.getDummyFeed();
      _isLoading = false;
      notifyListeners();
    });
  }

  void toggleLike(String postId) {
    final idx = _posts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;
    final post = _posts[idx];
    _posts[idx] = post.copyWith(
      isLiked: !post.isLiked,
      likeCount: post.isLiked ? post.likeCount - 1 : post.likeCount + 1,
    );
    notifyListeners();
  }

  void toggleFollow(String postId) {
    final idx = _posts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;
    final post = _posts[idx];
    _posts[idx] = post.copyWith(isFollowing: !post.isFollowing);
    notifyListeners();
  }

  void addComment(String postId, CommentModel comment) {
    final idx = _posts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;
    final post = _posts[idx];
    final updated = List<CommentModel>.from(post.previewComments)..insert(0, comment);
    _posts[idx] = post.copyWith(
      commentCount: post.commentCount + 1,
      previewComments: updated.take(2).toList(),
    );
    notifyListeners();
  }

  void addPost(PostModel post) {
    _posts.insert(0, post);
    notifyListeners();
  }
}