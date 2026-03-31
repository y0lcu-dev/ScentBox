import '../models/user_list_model.dart';
import '../../core/services/supabase_service.dart';

class UserListsRepository {
  final _client = SupabaseService.client;

  Future<List<UserListModel>> getUserLists(
    String userId, {
    int limit = 30,
  }) async {
    final response = await _client
        .from('lists')
        .select('id, user_id, title, description, slug, is_public, is_ranked, cover_image_url, perfume_count, like_count, created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);

    return response.map((e) => UserListModel.fromJson(e)).toList();
  }

  Future<UserListModel?> getListBySlug(String slug) async {
    final response = await _client
        .from('lists')
        .select()
        .eq('slug', slug)
        .maybeSingle();

    return response != null ? UserListModel.fromJson(response) : null;
  }

  Future<void> createList({
    required String title,
    String? description,
    bool isPublic = true,
    bool isRanked = false,
  }) async {
    final uid = _client.auth.currentUser!.id;
    final slug = '${uid.substring(0, 8)}-${DateTime.now().millisecondsSinceEpoch}';

    final result = await _client.from('lists').insert({
      'user_id': uid,
      'title': title.trim(),
      'description': description?.trim(),
      'slug': slug,
      'is_public': isPublic,
      'is_ranked': isRanked,
    }).select('id').single();

    // Record activity
    await _client.from('activities').insert({
      'user_id': uid,
      'activity_type': 'list_create',
      'list_id': result['id'],
    });
  }

  Future<void> deleteList(String listId) async {
    await _client.from('lists').delete().eq('id', listId);
  }
}
