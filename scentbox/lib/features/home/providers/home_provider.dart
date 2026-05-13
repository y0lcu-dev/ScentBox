import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/perfume_model.dart';
import '../../../shared/models/review_model.dart';
import '../../../shared/models/user_list_model.dart';
import '../../../shared/repositories/perfume_repository.dart';
import '../../../shared/repositories/review_repository.dart';
import '../../../shared/repositories/user_lists_repository.dart';

final perfumeRepositoryProvider = Provider<PerfumeRepository>(
  (_) => PerfumeRepository(),
);

final reviewRepositoryProvider = Provider<ReviewRepository>(
  (_) => ReviewRepository(),
);

final userListsRepositoryProvider = Provider<UserListsRepository>(
  (_) => UserListsRepository(),
);

final popularThisWeekProvider = FutureProvider<List<PerfumeModel>>((ref) {
  return ref.watch(perfumeRepositoryProvider).getPopularThisWeek();
});

final popularPerfumesProvider = FutureProvider<List<PerfumeModel>>((ref) {
  return ref.watch(perfumeRepositoryProvider).getPopularPerfumes();
});

final newestPerfumesProvider = FutureProvider<List<PerfumeModel>>((ref) {
  return ref.watch(perfumeRepositoryProvider).getNewestPerfumes();
});

final popularReviewsProvider = FutureProvider<List<ReviewModel>>((ref) {
  return ref.watch(reviewRepositoryProvider).getPopularReviews();
});

final popularListsProvider = FutureProvider<List<UserListModel>>((ref) {
  return ref.watch(userListsRepositoryProvider).getPopularLists();
});
