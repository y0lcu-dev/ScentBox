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

  // ─── Aggregate detail stats for a perfume ───────────────────────────────
  // Used on the perfume detail page to show averages of users' detail ratings
  // (longevity, sillage, value, season votes, gender impression votes).

  Future<PerfumeAggregateStats> getPerfumeAggregateStats(
    String perfumeId,
  ) async {
    final response = await _client
        .from('logs')
        .select('longevity, sillage, value_for_money, season, gender_impression')
        .eq('perfume_id', perfumeId);

    int longCount = 0;
    int longSum = 0;
    int silCount = 0;
    int silSum = 0;
    int valCount = 0;
    int valSum = 0;
    final seasonCounts = <String, int>{};
    final genderCounts = <String, int>{};

    for (final row in response) {
      final long = row['longevity'] as int?;
      final sil = row['sillage'] as int?;
      final val = row['value_for_money'] as int?;
      final seasons = (row['season'] as List<dynamic>?)?.cast<String>();
      final gender = row['gender_impression'] as String?;

      if (long != null) {
        longCount++;
        longSum += long;
      }
      if (sil != null) {
        silCount++;
        silSum += sil;
      }
      if (val != null) {
        valCount++;
        valSum += val;
      }
      if (seasons != null) {
        for (final s in seasons) {
          seasonCounts[s] = (seasonCounts[s] ?? 0) + 1;
        }
      }
      if (gender != null) {
        genderCounts[gender] = (genderCounts[gender] ?? 0) + 1;
      }
    }

    return PerfumeAggregateStats(
      longevityAvg: longCount == 0 ? null : longSum / longCount,
      sillageAvg: silCount == 0 ? null : silSum / silCount,
      valueAvg: valCount == 0 ? null : valSum / valCount,
      ratingsCount: longCount,
      seasonVotes: seasonCounts,
      genderVotes: genderCounts,
    );
  }
}

class PerfumeAggregateStats {
  final double? longevityAvg;     // 1-5
  final double? sillageAvg;       // 1-5
  final double? valueAvg;         // 1-5
  final int ratingsCount;
  final Map<String, int> seasonVotes;
  final Map<String, int> genderVotes;

  const PerfumeAggregateStats({
    required this.longevityAvg,
    required this.sillageAvg,
    required this.valueAvg,
    required this.ratingsCount,
    required this.seasonVotes,
    required this.genderVotes,
  });

  bool get isEmpty =>
      longevityAvg == null &&
      sillageAvg == null &&
      valueAvg == null &&
      seasonVotes.isEmpty &&
      genderVotes.isEmpty;
}
