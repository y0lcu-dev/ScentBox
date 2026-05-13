import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/perfume_model.dart';
import '../../../shared/models/review_model.dart';
import '../../../shared/repositories/log_repository.dart';
import '../../home/providers/home_provider.dart' hide reviewRepositoryProvider;
import '../../log/providers/log_provider.dart';
import '../../profile/providers/profile_provider.dart';

final perfumeDetailProvider =
    FutureProvider.family<PerfumeModel?, String>((ref, slug) {
  return ref.watch(perfumeRepositoryProvider).getPerfumeBySlug(slug);
});

final perfumeReviewsProvider =
    FutureProvider.family<List<ReviewModel>, String>((ref, perfumeId) {
  return ref.watch(reviewRepositoryProvider).getPerfumeReviews(perfumeId);
});

/// Set of review IDs the current user has liked, among the reviews of [perfumeId].
final myLikedReviewIdsProvider =
    FutureProvider.family<Set<String>, String>((ref, perfumeId) async {
  final reviews = await ref.watch(perfumeReviewsProvider(perfumeId).future);
  final ids = reviews.map((r) => r.id).toList();
  return ref.watch(reviewRepositoryProvider).getMyLikedReviewIds(ids);
});

/// Aggregated detail stats (longevity/sillage/value/season/gender)
/// for a perfume, computed from all users' logs.
final perfumeAggregateStatsProvider =
    FutureProvider.family<PerfumeAggregateStats, String>((ref, perfumeId) {
  return ref
      .watch(logRepositoryProvider)
      .getPerfumeAggregateStats(perfumeId);
});
