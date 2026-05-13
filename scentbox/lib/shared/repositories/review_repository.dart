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

  Future<List<ReviewModel>> getPopularReviews({int limit = 10}) async {
    final response = await _client
        .from('reviews')
        .select(
            '$_reviewWithPerfumeSelect, profiles(id, username, display_name, avatar_url)')
        .order('like_count', ascending: false)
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
        .order('created_at', ascending: false)
        .limit(limit);

    final reviews = response.map((e) => ReviewModel.fromJson(e)).toList();

    // Pin the current user's review to the top so it always appears.
    final uid = _client.auth.currentUser?.id;
    if (uid != null) {
      final mineIdx = reviews.indexWhere((r) => r.userId == uid);
      if (mineIdx > 0) {
        final mine = reviews.removeAt(mineIdx);
        reviews.insert(0, mine);
      } else if (mineIdx == -1) {
        // Not in the first [limit] — fetch it separately and prepend.
        final extra = await _client
            .from('reviews')
            .select(
                '$_reviewWithPerfumeSelect, profiles(id, username, display_name, avatar_url)')
            .eq('perfume_id', perfumeId)
            .eq('user_id', uid)
            .maybeSingle();
        if (extra != null) {
          reviews.insert(0, ReviewModel.fromJson(extra));
        }
      }
    }

    return reviews;
  }

  Future<void> createReview({
    required String perfumeId,
    required String body,
    String? title,
    double? rating,
    String? logId,
    int? longevityRating,
    int? sillageRating,
    int? valueRating,
    List<String> bestSeason = const [],
    List<String> bestOccasion = const [],
  }) async {
    final uid = _client.auth.currentUser!.id;
    await _client.from('reviews').insert({
      'user_id': uid,
      'perfume_id': perfumeId,
      'body': body.trim(),
      'title': title?.trim().isEmpty ?? true ? null : title?.trim(),
      'rating': rating,
      'log_id': logId,
      'longevity_rating': longevityRating,
      'sillage_rating': sillageRating,
      'value_rating': valueRating,
      'best_season': bestSeason.isEmpty ? null : bestSeason,
      'best_occasion': bestOccasion.isEmpty ? null : bestOccasion,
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

  // ─── Likes ───────────────────────────────────────────────────────────────

  Future<Set<String>> getMyLikedReviewIds(List<String> reviewIds) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || reviewIds.isEmpty) return {};

    final response = await _client
        .from('review_likes')
        .select('review_id')
        .eq('user_id', uid)
        .inFilter('review_id', reviewIds);

    return response.map((e) => e['review_id'] as String).toSet();
  }

  Future<void> likeReview(String reviewId) async {
    final uid = _client.auth.currentUser!.id;
    await _client.from('review_likes').insert({
      'user_id': uid,
      'review_id': reviewId,
    });

    await _client.from('activities').insert({
      'user_id': uid,
      'activity_type': 'like_review',
      'review_id': reviewId,
    });
  }

  Future<void> unlikeReview(String reviewId) async {
    final uid = _client.auth.currentUser!.id;
    await _client
        .from('review_likes')
        .delete()
        .eq('user_id', uid)
        .eq('review_id', reviewId);
  }
}
