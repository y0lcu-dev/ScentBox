import 'perfume_model.dart';
import 'profile_model.dart';

class ReviewModel {
  final String id;
  final String userId;
  final String perfumeId;
  final String? logId;
  final String? title;
  final String body;
  final double? rating;
  final int? longevityRating;
  final int? sillageRating;
  final int? valueRating;
  final List<String> bestSeason;
  final List<String> bestOccasion;
  final int likeCount;
  final DateTime createdAt;

  // Joined
  final PerfumeModel? perfume;
  final ProfileModel? profile;

  const ReviewModel({
    required this.id,
    required this.userId,
    required this.perfumeId,
    this.logId,
    this.title,
    required this.body,
    this.rating,
    this.longevityRating,
    this.sillageRating,
    this.valueRating,
    this.bestSeason = const [],
    this.bestOccasion = const [],
    this.likeCount = 0,
    required this.createdAt,
    this.perfume,
    this.profile,
  });

  factory ReviewModel.fromJson(Map<String, dynamic> json) => ReviewModel(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        perfumeId: json['perfume_id'] as String,
        logId: json['log_id'] as String?,
        title: json['title'] as String?,
        body: json['body'] as String,
        rating: (json['rating'] as num?)?.toDouble(),
        longevityRating: json['longevity_rating'] as int?,
        sillageRating: json['sillage_rating'] as int?,
        valueRating: json['value_rating'] as int?,
        bestSeason: (json['best_season'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        bestOccasion: (json['best_occasion'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        likeCount: (json['like_count'] as int?) ?? 0,
        createdAt: DateTime.parse(json['created_at'] as String),
        perfume: json['perfumes'] != null
            ? PerfumeModel.fromJson(json['perfumes'] as Map<String, dynamic>)
            : null,
        profile: json['profiles'] != null
            ? ProfileModel.fromJson(json['profiles'] as Map<String, dynamic>)
            : null,
      );

  String get bodyPreview =>
      body.length > 120 ? '${body.substring(0, 120)}…' : body;
}
