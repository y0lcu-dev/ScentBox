import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/perfume_model.dart';
import '../../../shared/models/user_list_model.dart';
import '../../profile/providers/profile_provider.dart';

/// Fetch a single list by slug for the detail screen.
final listBySlugProvider =
    FutureProvider.family<UserListModel?, String>((ref, slug) {
  return ref.watch(userListsRepositoryProvider).getListBySlug(slug);
});

/// Perfumes inside a list, by listId.
final listItemsProvider =
    FutureProvider.family<List<PerfumeModel>, String>((ref, listId) {
  return ref.watch(userListsRepositoryProvider).getListItems(listId);
});

/// The current user's lists (for the add-to-list sheet).
final myListsProvider = FutureProvider<List<UserListModel>>((ref) {
  return ref.watch(userListsRepositoryProvider).getMyLists();
});

/// Which of the current user's lists already contain [perfumeId].
final myListIdsContainingProvider =
    FutureProvider.family<Set<String>, String>((ref, perfumeId) {
  return ref
      .watch(userListsRepositoryProvider)
      .getMyListIdsContaining(perfumeId);
});
