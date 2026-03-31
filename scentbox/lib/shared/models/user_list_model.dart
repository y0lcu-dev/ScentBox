import 'perfume_model.dart';

class UserListModel {
  final String id;
  final String userId;
  final String title;
  final String? description;
  final String slug;
  final bool isPublic;
  final bool isRanked;
  final String? coverImageUrl;
  final int perfumeCount;
  final int likeCount;
  final DateTime createdAt;

  // Joined (first few perfumes for cover preview)
  final List<PerfumeModel> perfumePreviews;

  const UserListModel({
    required this.id,
    required this.userId,
    required this.title,
    this.description,
    required this.slug,
    this.isPublic = true,
    this.isRanked = false,
    this.coverImageUrl,
    this.perfumeCount = 0,
    this.likeCount = 0,
    required this.createdAt,
    this.perfumePreviews = const [],
  });

  factory UserListModel.fromJson(Map<String, dynamic> json) => UserListModel(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        title: json['title'] as String,
        description: json['description'] as String?,
        slug: json['slug'] as String,
        isPublic: (json['is_public'] as bool?) ?? true,
        isRanked: (json['is_ranked'] as bool?) ?? false,
        coverImageUrl: json['cover_image_url'] as String?,
        perfumeCount: (json['perfume_count'] as int?) ?? 0,
        likeCount: (json['like_count'] as int?) ?? 0,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}
