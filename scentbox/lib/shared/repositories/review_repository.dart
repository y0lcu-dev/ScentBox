import '../models/review_model.dart';
import '../../core/services/supabase_service.dart';

class ReviewRepository {
  final _client = SupabaseService.client;

  static const _reviewWithPerfumeSelect = '''
    id, user_id, perfume_id, log_id, title, body, rating,
    longevity_rating, sillage_rating, value_rating,
    best_season, best_occasion, like_count, created_at,
    perfumes(id, name, slug, thumbnail_url, brand_id,
      brands(id, name, slug, country, logo_url))
  ''';

  Future<List<ReviewModel>> getUserReviews(
    String userId, {
    int limit = 30,
  }) async {
    final response = await _client
        .from('reviews')
        .select(_reviewWithPerfumeSelect)
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);

    return response.map((e) => ReviewModel.fromJson(e)).toList();
  }

  Future<List<ReviewModel>> getPerfumeReviews(
    String perfumeId, {
    int limit = 20,
  }) async {
    final response = await _client
        .from('reviews')
        .select('$_reviewWithPerfumeSelect, profiles(id, username, display_name, avatar_url)')
        .eq('perfume_id', perfumeId)
        .order('like_count', ascending: false)
        .limit(limit);

    return response.map((e) => ReviewModel.fromJson(e)).toList();
  }

  Future<void> createReview({
    required String perfumeId,
    required String body,
    String? title,
    double? rating,
    String? logId,
  }) async {
    final uid = _client.auth.currentUser!.id;
    await _client.from('reviews').insert({
      'user_id': uid,
      'perfume_id': perfumeId,
      'body': body.trim(),
      'title': title?.trim(),
      'rating': rating,
      'log_id': logId,
    });

    // Record activity
    await _client.from('activities').insert({
      'user_id': uid,
      'activity_type': 'review',
      'perfume_id': perfumeId,
    });
  }

  Future<void> deleteReview(String reviewId) async {
    await _client.from('reviews').delete().eq('id', reviewId);
  }
}
