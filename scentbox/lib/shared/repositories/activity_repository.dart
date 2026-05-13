import '../models/activity_model.dart';
import '../../core/services/supabase_service.dart';

class ActivityRepository {
  final _client = SupabaseService.client;

  Future<List<ActivityModel>> getActivityFeed({
    required List<String> followingIds,
    int limit = 40,
  }) async {
    if (followingIds.isEmpty) return [];

    final response = await _client
        .from('activities')
        .select('''
          id, user_id, activity_type, perfume_id, review_id, list_id,
          target_user_id, created_at,
          profiles:profiles!activities_user_id_fkey(id, username, display_name, avatar_url),
          target_profiles:profiles!activities_target_user_id_fkey(id, username, display_name, avatar_url),
          perfumes(id, name, slug, thumbnail_url, brand_id,
            brands(id, name, slug, country, logo_url)),
          reviews(id, body, rating),
          lists(id, title, slug)
        ''')
        .inFilter('user_id', followingIds)
        .order('created_at', ascending: false)
        .limit(limit);

    return response.map((e) {
      final map = Map<String, dynamic>.from(e);
      // Truncate review body to snippet
      final review = map['reviews'] as Map<String, dynamic>?;
      if (review != null) {
        final body = review['body'] as String? ?? '';
        map['reviews'] = {
          ...review,
          'body': body.length > 100 ? '${body.substring(0, 100)}…' : body,
        };
      }
      return ActivityModel.fromJson(map);
    }).toList();
  }
}
