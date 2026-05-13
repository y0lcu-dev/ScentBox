import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_service.dart';
import '../models/brand_model.dart';
import '../models/perfume_model.dart';

class PerfumeRepository {
  final _client = SupabaseService.client;

  static const _perfumeSelect = '''
    id, name, slug, brand_id, gender, release_year,
    concentration, description, perfumer,
    image_url, thumbnail_url,
    avg_rating, rating_count, review_count, log_count, wishlist_count,
    brands(id, name, slug, country, logo_url)
  ''';

  static const _perfumeDetailSelect = '''
    id, name, slug, brand_id, gender, release_year,
    concentration, description, perfumer,
    image_url, thumbnail_url,
    avg_rating, rating_count, review_count, log_count, wishlist_count,
    brands(id, name, slug, country, logo_url),
    perfume_notes(layer, notes(id, name, slug, category)),
    perfume_accords(strength, accords(id, name, slug, color))
  ''';

  // ─── Popular This Week ───────────────────────────────────────────────────────

  Future<List<PerfumeModel>> getPopularPerfumes({int limit = AppConstants.pageSize}) async {
    final response = await _client
        .from('perfumes')
        .select(_perfumeSelect)
        .order('log_count', ascending: false)
        .limit(limit);

    return response.map((e) => PerfumeModel.fromJson(e)).toList();
  }

  // ─── Newest ──────────────────────────────────────────────────────────────────

  Future<List<PerfumeModel>> getNewestPerfumes({int limit = AppConstants.pageSize}) async {
    final response = await _client
        .from('perfumes')
        .select(_perfumeSelect)
        .order('created_at', ascending: false)
        .limit(limit);

    return response.map((e) => PerfumeModel.fromJson(e)).toList();
  }

  // ─── Popular This Week ───────────────────────────────────────────────────────
  // Aggregates log counts from the last 7 days client-side.

  Future<List<PerfumeModel>> getPopularThisWeek({int limit = 10}) async {
    final weekAgo =
        DateTime.now().subtract(const Duration(days: 7)).toIso8601String();

    final logsResponse = await _client
        .from('logs')
        .select('perfume_id')
        .gte('created_at', weekAgo);

    if (logsResponse.isEmpty) return getPopularPerfumes(limit: limit);

    final counts = <String, int>{};
    for (final row in logsResponse) {
      final id = row['perfume_id'] as String;
      counts[id] = (counts[id] ?? 0) + 1;
    }

    final topIds = (counts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(limit)
        .map((e) => e.key)
        .toList();

    final response = await _client
        .from('perfumes')
        .select(_perfumeSelect)
        .inFilter('id', topIds);

    final perfumes = response.map((e) => PerfumeModel.fromJson(e)).toList();
    perfumes.sort(
        (a, b) => (counts[b.id] ?? 0).compareTo(counts[a.id] ?? 0));
    return perfumes;
  }

  // ─── Search ──────────────────────────────────────────────────────────────────

  Future<List<PerfumeModel>> searchPerfumes(
    String query, {
    String? gender,
    int limit = AppConstants.pageSize,
  }) async {
    var q = _client.from('perfumes').select(_perfumeSelect);

    if (query.isNotEmpty) q = q.ilike('name', '%$query%');
    if (gender != null) q = q.eq('gender', gender);

    final response = await q.order('log_count', ascending: false).limit(limit);
    return response.map((e) => PerfumeModel.fromJson(e)).toList();
  }

  // ─── Detail ───────────────────────────────────────────────────────────────────

  Future<PerfumeModel?> getPerfumeBySlug(String slug) async {
    final response = await _client
        .from('perfumes')
        .select(_perfumeDetailSelect)
        .eq('slug', slug)
        .maybeSingle();

    if (response == null) return null;
    return PerfumeModel.fromJson(response);
  }

  // ─── Brand ────────────────────────────────────────────────────────────────

  Future<BrandModel?> getBrandBySlug(String slug) async {
    final response = await _client
        .from('brands')
        .select(
            'id, name, slug, country, description, logo_url, website_url, founded_year, perfume_count')
        .eq('slug', slug)
        .maybeSingle();
    if (response == null) return null;
    return BrandModel.fromJson(response);
  }

  Future<List<PerfumeModel>> getPerfumesByBrand(
    String brandId, {
    String sort = 'log_count',
    int limit = 60,
  }) async {
    final orderColumn = switch (sort) {
      'rating' => 'avg_rating',
      'newest' => 'created_at',
      'year' => 'release_year',
      _ => 'log_count',
    };

    final response = await _client
        .from('perfumes')
        .select(_perfumeSelect)
        .eq('brand_id', brandId)
        .order(orderColumn, ascending: false)
        .limit(limit);

    return response.map((e) => PerfumeModel.fromJson(e)).toList();
  }
}
