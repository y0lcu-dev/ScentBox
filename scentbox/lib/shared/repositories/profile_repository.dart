import '../models/profile_model.dart';
import '../../core/services/supabase_service.dart';

class ProfileRepository {
  final _client = SupabaseService.client;

  String? get _currentUserId => _client.auth.currentUser?.id;

  // ─── Fetch profile ────────────────────────────────────────────────────────

  Future<ProfileModel?> getProfileByUsername(String username) async {
    final response = await _client
        .from('profiles')
        .select()
        .eq('username', username)
        .maybeSingle();

    return response != null ? ProfileModel.fromJson(response) : null;
  }

  Future<ProfileModel?> getProfileById(String id) async {
    final response = await _client
        .from('profiles')
        .select()
        .eq('id', id)
        .maybeSingle();

    return response != null ? ProfileModel.fromJson(response) : null;
  }

  Future<ProfileModel?> getCurrentUserProfile() async {
    final uid = _currentUserId;
    if (uid == null) return null;
    return getProfileById(uid);
  }

  // ─── Follow status ────────────────────────────────────────────────────────

  Future<bool> isFollowing(String targetUserId) async {
    final uid = _currentUserId;
    if (uid == null) return false;

    final response = await _client
        .from('follows')
        .select('id')
        .eq('follower_id', uid)
        .eq('following_id', targetUserId)
        .maybeSingle();

    return response != null;
  }

  // ─── Follow / Unfollow ────────────────────────────────────────────────────

  Future<void> follow(String targetUserId) async {
    final uid = _currentUserId!;
    await _client.from('follows').insert({
      'follower_id': uid,
      'following_id': targetUserId,
    });
  }

  Future<void> unfollow(String targetUserId) async {
    final uid = _currentUserId!;
    await _client
        .from('follows')
        .delete()
        .eq('follower_id', uid)
        .eq('following_id', targetUserId);
  }

  // ─── Following IDs (for activity feed) ───────────────────────────────────

  Future<List<String>> getFollowingIds() async {
    final uid = _currentUserId;
    if (uid == null) return [];

    final response = await _client
        .from('follows')
        .select('following_id')
        .eq('follower_id', uid);

    return response.map((e) => e['following_id'] as String).toList();
  }

  // ─── Search users ─────────────────────────────────────────────────────────

  Future<List<ProfileModel>> searchUsers(String query) async {
    final response = await _client
        .from('profiles')
        .select()
        .ilike('username', '%$query%')
        .limit(20);

    return response.map((e) => ProfileModel.fromJson(e)).toList();
  }
}
