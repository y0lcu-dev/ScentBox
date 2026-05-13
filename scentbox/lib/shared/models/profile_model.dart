class ProfileModel {
  final String id;
  final String username;
  final String? displayName;
  final String? bio;
  final String? avatarUrl;
  final String? contactEmail;

  final int logCount;
  final int reviewCount;
  final int listCount;
  final int followingCount;
  final int followersCount;

  const ProfileModel({
    required this.id,
    required this.username,
    this.displayName,
    this.bio,
    this.avatarUrl,
    this.contactEmail,
    this.logCount = 0,
    this.reviewCount = 0,
    this.listCount = 0,
    this.followingCount = 0,
    this.followersCount = 0,
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) => ProfileModel(
        id: json['id'] as String,
        username: json['username'] as String,
        displayName: json['display_name'] as String?,
        bio: json['bio'] as String?,
        avatarUrl: json['avatar_url'] as String?,
        contactEmail: json['contact_email'] as String?,
        logCount: (json['log_count'] as int?) ?? 0,
        reviewCount: (json['review_count'] as int?) ?? 0,
        listCount: (json['list_count'] as int?) ?? 0,
        followingCount: (json['following_count'] as int?) ?? 0,
        followersCount: (json['followers_count'] as int?) ?? 0,
      );

  String get name => displayName ?? username;
}
