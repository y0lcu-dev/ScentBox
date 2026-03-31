import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_service.dart';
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
}
