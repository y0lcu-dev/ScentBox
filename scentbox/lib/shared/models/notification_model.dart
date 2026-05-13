import 'perfume_model.dart';
import 'profile_model.dart';
import 'review_model.dart';

class NotificationModel {
  final String id;
  final String recipientId;
  final String actorId;
  final String type; // 'follow' | 'like_review' | 'review_on_log' | 'list_like'
  final String? reviewId;
  final String? listId;
  final String? perfumeId;
  final DateTime? readAt;
  final DateTime createdAt;

  // Joined
  final ProfileModel? actor;
  final PerfumeModel? perfume;
  final ReviewModel? review;
  final String? listTitle;

  const NotificationModel({
    required this.id,
    required this.recipientId,
    required this.actorId,
    required this.type,
    this.reviewId,
    this.listId,
    this.perfumeId,
    this.readAt,
    required this.createdAt,
    this.actor,
    this.perfume,
    this.review,
    this.listTitle,
  });

  bool get isUnread => readAt == null;

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    final review = json['reviews'] as Map<String, dynamic>?;
    final list = json['lists'] as Map<String, dynamic>?;
    return NotificationModel(
      id: json['id'] as String,
      recipientId: json['recipient_id'] as String,
      actorId: json['actor_id'] as String,
      type: json['type'] as String,
      reviewId: json['review_id'] as String?,
      listId: json['list_id'] as String?,
      perfumeId: json['perfume_id'] as String?,
      readAt: json['read_at'] != null
          ? DateTime.parse(json['read_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      actor: json['actor'] != null
          ? ProfileModel.fromJson(json['actor'] as Map<String, dynamic>)
          : null,
      perfume: json['perfumes'] != null
          ? PerfumeModel.fromJson(json['perfumes'] as Map<String, dynamic>)
          : null,
      review: review != null ? ReviewModel.fromJson(review) : null,
      listTitle: list?['title'] as String?,
    );
  }
}
