class PostModel {
  final String id;
  final String userId;
  final String userName;
  final String userCity;
  final String? userPhotoUrl;
  final String? text;
  final String? mediaUrl;
  final String mediaType; // 'text' | 'image' | 'video'
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final bool isFollowing;
  final int matchScore;
  final DateTime createdAt;
  final List<CommentModel> previewComments;

  PostModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userCity,
    this.userPhotoUrl,
    this.text,
    this.mediaUrl,
    this.mediaType = 'text',
    this.likeCount = 0,
    this.commentCount = 0,
    this.isLiked = false,
    this.isFollowing = false,
    this.matchScore = 0,
    required this.createdAt,
    this.previewComments = const [],
  });

  PostModel copyWith({
    bool? isLiked,
    int? likeCount,
    bool? isFollowing,
    int? commentCount,
    List<CommentModel>? previewComments,
  }) {
    return PostModel(
      id: id,
      userId: userId,
      userName: userName,
      userCity: userCity,
      userPhotoUrl: userPhotoUrl,
      text: text,
      mediaUrl: mediaUrl,
      mediaType: mediaType,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
      isFollowing: isFollowing ?? this.isFollowing,
      matchScore: matchScore,
      createdAt: createdAt,
      previewComments: previewComments ?? this.previewComments,
    );
  }

  String get timeAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    return '${diff.inDays} days ago';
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
  final DateTime createdAt;

  CommentModel({
    required this.id,
    required this.userId,
    required this.userName,
    this.userPhotoUrl,
    required this.text,
    required this.createdAt,
  });

  String get timeAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    return '${diff.inDays} days ago';
  }

  String get initials {
    final parts = userName.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return userName.isNotEmpty ? userName[0].toUpperCase() : '?';
  }
}

class SocialUserModel {
  final String userId;
  final String name;
  final String city;
  final String? photoUrl;
  final int matchScore;
  final int postsCount;
  final int followersCount;
  final int followingCount;
  final bool isFollowing;
  final String? bio;
  final String profession;
  final int age;

  SocialUserModel({
    required this.userId,
    required this.name,
    required this.city,
    this.photoUrl,
    this.matchScore = 0,
    this.postsCount = 0,
    this.followersCount = 0,
    this.followingCount = 0,
    this.isFollowing = false,
    this.bio,
    this.profession = '',
    this.age = 0,
  });

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  SocialUserModel copyWith({bool? isFollowing, int? followersCount}) {
    return SocialUserModel(
      userId: userId,
      name: name,
      city: city,
      photoUrl: photoUrl,
      matchScore: matchScore,
      postsCount: postsCount,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount,
      isFollowing: isFollowing ?? this.isFollowing,
      bio: bio,
      profession: profession,
      age: age,
    );
  }
}