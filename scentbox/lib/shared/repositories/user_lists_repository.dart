import '../models/perfume_model.dart';
import '../models/user_list_model.dart';
import '../../core/services/supabase_service.dart';

class UserListsRepository {
  final _client = SupabaseService.client;

  static const _listSelect =
      'id, user_id, title, description, slug, is_public, is_ranked, '
      'cover_image_url, perfume_count, like_count, created_at';

  Future<List<UserListModel>> getUserLists(
    String userId, {
    int limit = 30,
  }) async {
    final response = await _client
        .from('lists')
        .select(_listSelect)
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);

    return response.map((e) => UserListModel.fromJson(e)).toList();
  }

  Future<List<UserListModel>> getMyLists({int limit = 50}) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return [];
    return getUserLists(uid, limit: limit);
  }

  Future<List<UserListModel>> getPopularLists({int limit = 10}) async {
    final response = await _client
        .from('lists')
        .select(_listSelect)
        .eq('is_public', true)
        .order('like_count', ascending: false)
        .limit(limit);

    return response.map((e) => UserListModel.fromJson(e)).toList();
  }

  Future<UserListModel?> getListBySlug(String slug) async {
    final response = await _client
        .from('lists')
        .select(_listSelect)
        .eq('slug', slug)
        .maybeSingle();

    return response != null ? UserListModel.fromJson(response) : null;
  }

  Future<String> createList({
    required String title,
    String? description,
    bool isPublic = true,
    bool isRanked = false,
  }) async {
    final uid = _client.auth.currentUser!.id;
    final slug =
        '${uid.substring(0, 8)}-${DateTime.now().millisecondsSinceEpoch}';

    final result = await _client.from('lists').insert({
      'user_id': uid,
      'title': title.trim(),
      'description': description?.trim(),
      'slug': slug,
      'is_public': isPublic,
      'is_ranked': isRanked,
    }).select('id').single();

    final listId = result['id'] as String;

    await _client.from('activities').insert({
      'user_id': uid,
      'activity_type': 'list_create',
      'list_id': listId,
    });

    return listId;
  }

  Future<void> deleteList(String listId) async {
    await _client.from('lists').delete().eq('id', listId);
  }

  // ─── List items ──────────────────────────────────────────────────────────

  /// Perfumes inside a list, ordered by position (ranked) or added_at.
  Future<List<PerfumeModel>> getListItems(String listId) async {
    final response = await _client
        .from('list_items')
        .select('''
          position, added_at, notes,
          perfumes(id, name, slug, thumbnail_url, image_url, gender,
            concentration, release_year, avg_rating, rating_count,
            log_count, brand_id,
            brands(id, name, slug, country, logo_url))
        ''')
        .eq('list_id', listId)
        .order('position', ascending: true)
        .order('added_at', ascending: false);

    return response
        .where((e) => e['perfumes'] != null)
        .map((e) =>
            PerfumeModel.fromJson(e['perfumes'] as Map<String, dynamic>))
        .toList();
  }

  Future<void> addPerfumeToList({
    required String listId,
    required String perfumeId,
  }) async {
    await _client.from('list_items').insert({
      'list_id': listId,
      'perfume_id': perfumeId,
    });
  }

  Future<void> removePerfumeFromList({
    required String listId,
    required String perfumeId,
  }) async {
    await _client
        .from('list_items')
        .delete()
        .eq('list_id', listId)
        .eq('perfume_id', perfumeId);
  }

  /// IDs of the current user's lists that already contain [perfumeId].
  /// Used by the add-to-list sheet to pre-check existing lists.
  Future<Set<String>> getMyListIdsContaining(String perfumeId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return {};

    final response = await _client
        .from('list_items')
        .select('list_id, lists!inner(user_id)')
        .eq('perfume_id', perfumeId)
        .eq('lists.user_id', uid);

    return response.map((e) => e['list_id'] as String).toSet();
  }
}
