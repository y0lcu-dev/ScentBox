import 'perfume_model.dart';
import 'profile_model.dart';

class ActivityModel {
  final String id;
  final String userId;
  final String activityType; // 'log' | 'review' | 'list_create' | 'follow' | 'like_review'
  final String? perfumeId;
  final String? reviewId;
  final String? listId;
  final String? targetUserId;
  final DateTime createdAt;

  // Joined
  final ProfileModel? profile;
  final PerfumeModel? perfume;
  final ProfileModel? targetProfile;

  // Enrichment — filled in for certain activity types
  final String? logStatus;      // for 'log' type
  final double? reviewRating;   // for 'review' type
  final String? reviewSnippet;  // for 'review' type
  final String? listTitle;      // for 'list_create' type

  const ActivityModel({
    required this.id,
    required this.userId,
    required this.activityType,
    this.perfumeId,
    this.reviewId,
    this.listId,
    this.targetUserId,
    required this.createdAt,
    this.profile,
    this.perfume,
    this.targetProfile,
    this.logStatus,
    this.reviewRating,
    this.reviewSnippet,
    this.listTitle,
  });

  factory ActivityModel.fromJson(Map<String, dynamic> json) {
    final review = json['reviews'] as Map<String, dynamic>?;
    final list = json['lists'] as Map<String, dynamic>?;
    return ActivityModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      activityType: json['activity_type'] as String,
      perfumeId: json['perfume_id'] as String?,
      reviewId: json['review_id'] as String?,
      listId: json['list_id'] as String?,
      targetUserId: json['target_user_id'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      profile: json['profiles'] != null
          ? ProfileModel.fromJson(json['profiles'] as Map<String, dynamic>)
          : null,
      perfume: json['perfumes'] != null
          ? PerfumeModel.fromJson(json['perfumes'] as Map<String, dynamic>)
          : null,
      targetProfile: json['target_profiles'] != null
          ? ProfileModel.fromJson(
              json['target_profiles'] as Map<String, dynamic>)
          : null,
      reviewRating: (review?['rating'] as num?)?.toDouble(),
      reviewSnippet: review?['body'] as String?,
      listTitle: list?['title'] as String?,
    );
  }

  String get description => switch (activityType) {
        'log' => perfume != null
            ? '${perfume!.name} parfümünü logladı'
            : 'Bir parfüm logladı',
        'review' => perfume != null
            ? '${perfume!.name} için yorum yazdı'
            : 'Bir yorum yazdı',
        'list_create' => 'Yeni bir liste oluşturdu',
        'follow' => targetProfile != null
            ? '${targetProfile!.name} takip etmeye başladı'
            : 'Birisini takip etmeye başladı',
        'like_review' => 'Bir yorumu beğendi',
        _ => 'Bir şeyler yaptı',
      };
}
