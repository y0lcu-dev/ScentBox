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

    await _client.from('activities').insert({
      'user_id': uid,
      'activity_type': 'follow',
      'target_user_id': targetUserId,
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

  // ─── Update profile ──────────────────────────────────────────────────────

  /// Updates the current user's profile. Pass null to leave a field unchanged.
  /// Pass '' (empty string) to clear bio or contactEmail.
  Future<void> updateProfile({
    String? displayName,
    String? bio,
    String? avatarUrl,
    String? contactEmail,
  }) async {
    final uid = _currentUserId;
    if (uid == null) return;

    final payload = <String, dynamic>{
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (displayName != null) payload['display_name'] = displayName.trim();
    if (bio != null) payload['bio'] = bio.trim().isEmpty ? null : bio.trim();
    if (avatarUrl != null) payload['avatar_url'] = avatarUrl;
    if (contactEmail != null) {
      payload['contact_email'] =
          contactEmail.trim().isEmpty ? null : contactEmail.trim();
    }

    await _client.from('profiles').update(payload).eq('id', uid);
  }

  /// Checks whether a username is already taken (case-insensitive),
  /// excluding the current user.
  Future<bool> isUsernameTaken(String username) async {
    final uid = _currentUserId;
    var query = _client
        .from('profiles')
        .select('id')
        .ilike('username', username.trim());
    if (uid != null) query = query.neq('id', uid);
    final response = await query.maybeSingle();
    return response != null;
  }

  Future<void> updateUsername(String username) async {
    final uid = _currentUserId;
    if (uid == null) return;
    await _client
        .from('profiles')
        .update({'username': username.trim().toLowerCase()})
        .eq('id', uid);
  }
}
