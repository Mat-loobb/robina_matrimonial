class PostModel {
  final String id;
  final String userId;
  final String userName;
  final String userCity;
  final String? userPhotoUrl;
  final String? userCode;
  final String? verificationStatus; // ✅ NEW
  final String? text;
  final String? mediaUrl;
  final String mediaType;
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final bool isMine;
  final DateTime createdAt;
  final List<CommentModel> previewComments;

  PostModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userCity,
    this.userPhotoUrl,
    this.userCode,
    this.verificationStatus, // ✅ NEW
    this.text,
    this.mediaUrl,
    this.mediaType = 'text',
    this.likeCount = 0,
    this.commentCount = 0,
    this.isLiked = false,
    this.isMine = false,
    required this.createdAt,
    this.previewComments = const [],
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate = DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now();
    if (!parsedDate.isUtc) {
      parsedDate = DateTime.parse("${json['created_at']}Z").toLocal();
    } else {
      parsedDate = parsedDate.toLocal();
    }

    return PostModel(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? '',
      userName: json['user_name'] ?? 'Unknown',
      userCity: json['user_city'] ?? '',
      userPhotoUrl: json['user_photo'],
      userCode: json['user_code'],
      verificationStatus: json['verification_status'], // ✅ NEW
      text: json['text'],
      mediaUrl: json['media_url'],
      mediaType: json['media_type'] ?? 'text',
      likeCount: json['like_count'] ?? 0,
      commentCount: json['comment_count'] ?? 0,
      isLiked: json['is_liked'] ?? false,
      isMine: json['is_mine'] ?? false,
      createdAt: parsedDate,
      previewComments: (json['preview_comments'] as List<dynamic>? ?? [])
          .map((c) => CommentModel.fromJson(c))
          .toList(),
    );
  }

  PostModel copyWith({
    bool? isLiked,
    int? likeCount,
    int? commentCount,
    List<CommentModel>? previewComments,
  }) {
    return PostModel(
      id: id,
      userId: userId,
      userName: userName,
      userCity: userCity,
      userPhotoUrl: userPhotoUrl,
      userCode: userCode,
      verificationStatus: verificationStatus, // ✅ NEW
      text: text,
      mediaUrl: mediaUrl,
      mediaType: mediaType,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
      isMine: isMine,
      createdAt: createdAt,
      previewComments: previewComments ?? this.previewComments,
    );
  }

  String get timeAgo {
    final now = DateTime.now();
    final diff = now.difference(createdAt);
    if (diff.inSeconds < 0) return 'Just now';
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }

  String get initials {
    final parts = userName.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return userName.isNotEmpty ? userName[0].toUpperCase() : '?';
  }
}

class CommentModel {
  final String id;
  final String userId;
  final String userName;
  final String? userPhotoUrl;
  final String text;
  final int likeCount;
  final bool isLiked;
  final bool isMine;
  final String? parentId;
  final List<CommentModel> replies;
  final DateTime createdAt;

  CommentModel({
    required this.id,
    required this.userId,
    required this.userName,
    this.userPhotoUrl,
    required this.text,
    this.likeCount = 0,
    this.isLiked = false,
    this.isMine = false,
    this.parentId,
    this.replies = const [],
    required this.createdAt,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate = DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now();
    if (!parsedDate.isUtc) {
      parsedDate = DateTime.parse("${json['created_at']}Z").toLocal();
    } else {
      parsedDate = parsedDate.toLocal();
    }

    return CommentModel(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? '',
      userName: json['user_name'] ?? 'Unknown',
      userPhotoUrl: json['user_photo'],
      text: json['text'] ?? '',
      likeCount: json['like_count'] ?? 0,
      isLiked: json['is_liked'] ?? false,
      isMine: json['is_mine'] ?? false,
      parentId: json['parent_id'],
      replies: (json['replies'] as List<dynamic>? ?? [])
          .map((r) => CommentModel.fromJson(r))
          .toList(),
      createdAt: parsedDate,
    );
  }

  CommentModel copyWith({bool? isLiked, int? likeCount}) {
    return CommentModel(
      id: id,
      userId: userId,
      userName: userName,
      userPhotoUrl: userPhotoUrl,
      text: text,
      likeCount: likeCount ?? this.likeCount,
      isLiked: isLiked ?? this.isLiked,
      isMine: isMine,
      parentId: parentId,
      replies: replies,
      createdAt: createdAt,
    );
  }

  String get timeAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  String get initials {
    final parts = userName.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return userName.isNotEmpty ? userName[0].toUpperCase() : '?';
  }
}

class SocialProfileModel {
  final String userId;
  final String userName;
  final String userCode;
  final String city;
  final String? photo;
  final String? verificationStatus; // ✅ NEW
  final int postsCount;
  final int totalLikes;
  final int totalComments;
  final List<PostModel> posts;

  SocialProfileModel({
    required this.userId,
    required this.userName,
    required this.userCode,
    required this.city,
    this.photo,
    this.verificationStatus, // ✅ NEW
    required this.postsCount,
    required this.totalLikes,
    required this.totalComments,
    required this.posts,
  });

  factory SocialProfileModel.fromJson(Map<String, dynamic> json) {
    return SocialProfileModel(
      userId: json['user_id'] ?? '',
      userName: json['user_name'] ?? '',
      userCode: json['user_code'] ?? '',
      city: json['city'] ?? '',
      photo: json['photo'],
      verificationStatus: json['verification_status'], // ✅ NEW
      postsCount: json['posts_count'] ?? 0,
      totalLikes: json['total_likes'] ?? 0,
      totalComments: json['total_comments'] ?? 0,
      posts: (json['posts'] as List<dynamic>? ?? [])
          .map((p) => PostModel.fromJson(p))
          .toList(),
    );
  }

  String get initials {
    final parts = userName.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return userName.isNotEmpty ? userName[0].toUpperCase() : '?';
  }
}