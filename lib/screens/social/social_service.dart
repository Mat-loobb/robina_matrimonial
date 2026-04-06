import 'post_model.dart';

class SocialService {
  // ── Dummy Posts Feed ────────────────────────────────────────────────────────
  static List<PostModel> getDummyFeed() {
    return [
      PostModel(
        id: 'p1',
        userId: 'u1',
        userName: 'Sara Raza',
        userCity: 'Lahore',
        text: 'Beautiful morning walk in Lahore today! The weather is absolutely perfect 🌿',
        mediaType: 'image',
        mediaUrl: '',
        likeCount: 34,
        commentCount: 8,
        isLiked: false,
        isFollowing: false,
        matchScore: 92,
        createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
        previewComments: [
          CommentModel(id: 'c1', userId: 'u5', userName: 'Ali Khan', text: 'MashAllah! Beautiful!', createdAt: DateTime.now().subtract(const Duration(minutes: 2))),
        ],
      ),
      PostModel(
        id: 'p2',
        userId: 'u2',
        userName: 'Fatima Khan',
        userCity: 'Karachi',
        mediaType: 'video',
        mediaUrl: '',
        text: 'Weekend cooking session — made my grandmother\'s special biryani recipe!',
        likeCount: 67,
        commentCount: 14,
        isLiked: true,
        isFollowing: true,
        matchScore: 87,
        createdAt: DateTime.now().subtract(const Duration(minutes: 20)),
        previewComments: [
          CommentModel(id: 'c2', userId: 'u6', userName: 'Nida Raza', text: 'That looks amazing!', createdAt: DateTime.now().subtract(const Duration(minutes: 10))),
        ],
      ),
      PostModel(
        id: 'p3',
        userId: 'u3',
        userName: 'Zara Ahmed',
        userCity: 'Islamabad',
        text: '"The greatest happiness of life is the conviction that we are loved." — Victor Hugo\n\nAlways be grateful for the little moments.',
        mediaType: 'text',
        likeCount: 23,
        commentCount: 5,
        isLiked: false,
        isFollowing: false,
        matchScore: 79,
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
        previewComments: [],
      ),
      PostModel(
        id: 'p4',
        userId: 'u4',
        userName: 'Ayesha Malik',
        userCity: 'Multan',
        text: 'Visited the beautiful Multan shrines today. Such a rich cultural heritage!',
        mediaType: 'image',
        mediaUrl: '',
        likeCount: 45,
        commentCount: 11,
        isLiked: false,
        isFollowing: true,
        matchScore: 74,
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
        previewComments: [
          CommentModel(id: 'c3', userId: 'u7', userName: 'Hassan Ali', text: 'Multan is so beautiful!', createdAt: DateTime.now().subtract(const Duration(hours: 2))),
        ],
      ),
      PostModel(
        id: 'p5',
        userId: 'u5',
        userName: 'Maria Siddiqui',
        userCity: 'Rawalpindi',
        text: 'Started my morning with Fajr and a good book. Life feels so peaceful.',
        mediaType: 'text',
        likeCount: 18,
        commentCount: 3,
        isLiked: true,
        isFollowing: false,
        matchScore: 68,
        createdAt: DateTime.now().subtract(const Duration(hours: 5)),
        previewComments: [],
      ),
    ];
  }

  // ── Dummy Comments ──────────────────────────────────────────────────────────
  static List<CommentModel> getDummyComments(String postId) {
    return [
      CommentModel(id: 'c1', userId: 'u5', userName: 'Ali Khan', text: 'MashAllah! So beautiful!', createdAt: DateTime.now().subtract(const Duration(minutes: 2))),
      CommentModel(id: 'c2', userId: 'u6', userName: 'Nida Raza', text: 'Absolutely love this!', createdAt: DateTime.now().subtract(const Duration(minutes: 8))),
      CommentModel(id: 'c3', userId: 'u7', userName: 'Hassan Ali', text: 'Great post, keep it up!', createdAt: DateTime.now().subtract(const Duration(minutes: 15))),
      CommentModel(id: 'c4', userId: 'u8', userName: 'Sana Sheikh', text: 'This made my day 😊', createdAt: DateTime.now().subtract(const Duration(minutes: 22))),
    ];
  }

  // ── Dummy User Profiles ─────────────────────────────────────────────────────
  static SocialUserModel getDummyUser(String userId) {
    final users = {
      'u1': SocialUserModel(userId: 'u1', name: 'Sara Raza', city: 'Lahore', matchScore: 92, postsCount: 22, followersCount: 142, followingCount: 67, isFollowing: false, bio: 'Software Engineer | Love cooking and reading | Looking for a kind-hearted partner.', profession: 'Software Engineer', age: 25),
      'u2': SocialUserModel(userId: 'u2', name: 'Fatima Khan', city: 'Karachi', matchScore: 87, postsCount: 14, followersCount: 89, followingCount: 34, isFollowing: true, bio: 'Teacher by profession, baker by heart. Simple living, high thinking.', profession: 'Teacher', age: 23),
      'u3': SocialUserModel(userId: 'u3', name: 'Zara Ahmed', city: 'Islamabad', matchScore: 79, postsCount: 31, followersCount: 203, followingCount: 91, isFollowing: false, bio: 'Designer & creative soul. Love art, travel, and good food.', profession: 'Graphic Designer', age: 26),
      'u4': SocialUserModel(userId: 'u4', name: 'Ayesha Malik', city: 'Multan', matchScore: 74, postsCount: 9, followersCount: 56, followingCount: 43, isFollowing: true, bio: 'Doctor | Nature lover | Quran reciter.', profession: 'Doctor', age: 27),
    };
    return users[userId] ?? SocialUserModel(userId: userId, name: 'Unknown User', city: 'Pakistan', matchScore: 60, postsCount: 5, followersCount: 20, followingCount: 10, profession: 'Professional', age: 24);
  }

  static List<SocialUserModel> getDummyFollowers(String userId) {
    return [
      SocialUserModel(userId: 'f1', name: 'Ali Khan', city: 'Karachi', matchScore: 88, isFollowing: true, profession: 'Engineer', age: 28),
      SocialUserModel(userId: 'f2', name: 'Nida Raza', city: 'Lahore', matchScore: 76, isFollowing: false, profession: 'Teacher', age: 24),
      SocialUserModel(userId: 'f3', name: 'Maria Baig', city: 'Multan', matchScore: 71, isFollowing: true, profession: 'Doctor', age: 26),
      SocialUserModel(userId: 'f4', name: 'Zoya Hussain', city: 'Islamabad', matchScore: 65, isFollowing: false, profession: 'Designer', age: 25),
      SocialUserModel(userId: 'f5', name: 'Hina Shah', city: 'Faisalabad', matchScore: 61, isFollowing: false, profession: 'Accountant', age: 27),
    ];
  }

  static List<SocialUserModel> getDummyFollowing(String userId) {
    return [
      SocialUserModel(userId: 'u2', name: 'Fatima Khan', city: 'Karachi', matchScore: 87, isFollowing: true, profession: 'Teacher', age: 23),
      SocialUserModel(userId: 'u3', name: 'Zara Ahmed', city: 'Islamabad', matchScore: 79, isFollowing: true, profession: 'Designer', age: 26),
      SocialUserModel(userId: 'u1', name: 'Sara Raza', city: 'Lahore', matchScore: 92, isFollowing: true, profession: 'Engineer', age: 25),
    ];
  }

  static List<PostModel> getDummyUserPosts(String userId) {
    return getDummyFeed().where((p) => p.userId == userId).toList();
  }
}