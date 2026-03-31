import '../models/log_model.dart';
import '../../core/services/supabase_service.dart';

class LogRepository {
  final _client = SupabaseService.client;

  static const _logWithPerfumeSelect = '''
    id, user_id, perfume_id, rating, review_text, status,
    logged_date, is_favorite, created_at,
    longevity, sillage, value_for_money, season, gender_impression,
    perfumes(id, name, slug, thumbnail_url, avg_rating, brand_id,
      brands(id, name, slug, country, logo_url))
  ''';

  String? get _currentUserId => _client.auth.currentUser?.id;

  // ─── Get single log for current user + perfume ───────────────────────────

  Future<LogModel?> getUserLog(String perfumeId) async {
    final uid = _currentUserId;
    if (uid == null) return null;

    final response = await _client
        .from('logs')
        .select()
        .eq('user_id', uid)
        .eq('perfume_id', perfumeId)
        .maybeSingle();

    return response != null ? LogModel.fromJson(response) : null;
  }

  // ─── Upsert ──────────────────────────────────────────────────────────────

  Future<void> upsertLog({
    required String perfumeId,
    required LogStatus status,
    double? rating,
    String? reviewText,
    int? longevity,
    int? sillage,
    int? valueForMoney,
    List<LogSeason> season = const [],
    GenderImpression? genderImpression,
  }) async {
    final uid = _currentUserId!;
    await _client.from('logs').upsert(
      {
        'user_id': uid,
        'perfume_id': perfumeId,
        'status': status.value,
        'rating': rating,
        'review_text':
            reviewText?.trim().isEmpty ?? true ? null : reviewText?.trim(),
        'logged_date': DateTime.now().toIso8601String().split('T')[0],
        'longevity': longevity,
        'sillage': sillage,
        'value_for_money': valueForMoney,
        'season': season.map((s) => s.value).toList(),
        'gender_impression': genderImpression?.value,
      },
      onConflict: 'user_id,perfume_id',
    );

    // Record activity (upsert so re-logging doesn't spam feed)
    await _client.from('activities').upsert(
      {
        'user_id': uid,
        'activity_type': 'log',
        'perfume_id': perfumeId,
      },
      onConflict: 'user_id,activity_type,perfume_id',
      ignoreDuplicates: false,
    );
  }

  // ─── Delete ──────────────────────────────────────────────────────────────

  Future<void> deleteLog(String perfumeId) async {
    final uid = _currentUserId!;
    await _client
        .from('logs')
        .delete()
        .eq('user_id', uid)
        .eq('perfume_id', perfumeId);
  }

  // ─── Get logs for profile page ────────────────────────────────────────────

  Future<List<LogModel>> getUserLogs(
    String userId, {
    LogStatus? status,
    int limit = 60,
  }) async {
    var q = _client
        .from('logs')
        .select(_logWithPerfumeSelect)
        .eq('user_id', userId);

    if (status != null) q = q.eq('status', status.value);

    final response =
        await q.order('logged_date', ascending: false).limit(limit);

    return response.map((e) => LogModel.fromJson(e)).toList();
  }

  // ─── Get recent logs for activity feed ───────────────────────────────────

  Future<List<LogModel>> getRecentLogs({
    required List<String> userIds,
    int limit = 40,
  }) async {
    if (userIds.isEmpty) return [];

    final response = await _client
        .from('logs')
        .select(_logWithPerfumeSelect)
        .inFilter('user_id', userIds)
        .order('created_at', ascending: false)
        .limit(limit);

    return response.map((e) => LogModel.fromJson(e)).toList();
  }
}
