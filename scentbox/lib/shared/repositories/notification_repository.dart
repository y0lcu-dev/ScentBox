import '../models/notification_model.dart';
import '../../core/services/supabase_service.dart';

class NotificationRepository {
  final _client = SupabaseService.client;

  Future<List<NotificationModel>> getNotifications({int limit = 50}) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return [];

    final response = await _client
        .from('notifications')
        .select('''
          id, recipient_id, actor_id, type, review_id, list_id, perfume_id,
          read_at, created_at,
          actor:profiles!notifications_actor_id_fkey(id, username, display_name, avatar_url),
          reviews(id, body, rating, perfume_id,
            perfumes(id, name, slug, thumbnail_url, brand_id,
              brands(id, name, slug, country, logo_url))),
          lists(id, title, slug),
          perfumes(id, name, slug, thumbnail_url, brand_id,
            brands(id, name, slug, country, logo_url))
        ''')
        .eq('recipient_id', uid)
        .order('created_at', ascending: false)
        .limit(limit);

    return response.map((e) => NotificationModel.fromJson(e)).toList();
  }

  Future<int> getUnreadCount() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return 0;
    final response = await _client
        .from('notifications')
        .select('id')
        .eq('recipient_id', uid)
        .isFilter('read_at', null);
    return response.length;
  }

  /// Marks all of the current user's unread notifications as read.
  Future<void> markAllRead() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toIso8601String()})
        .eq('recipient_id', uid)
        .isFilter('read_at', null);
  }

  /// Marks a single notification as read.
  Future<void> markRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toIso8601String()})
        .eq('id', notificationId);
  }

  // ─── FCM device registration ────────────────────────────────────────────

  /// Upserts a FCM token for the current user.
  Future<void> registerDevice({
    required String fcmToken,
    required String platform,
    String? deviceName,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    await _client.from('user_devices').upsert(
      {
        'user_id': uid,
        'fcm_token': fcmToken,
        'platform': platform,
        'device_name': deviceName,
        'last_seen_at': DateTime.now().toIso8601String(),
      },
      onConflict: 'fcm_token',
    );
  }

  Future<void> unregisterDevice(String fcmToken) async {
    await _client.from('user_devices').delete().eq('fcm_token', fcmToken);
  }
}
