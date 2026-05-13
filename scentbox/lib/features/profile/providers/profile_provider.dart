import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/profile_model.dart';
import '../../../shared/models/review_model.dart';
import '../../../shared/models/user_list_model.dart';
import '../../../shared/repositories/profile_repository.dart';
import '../../../shared/repositories/review_repository.dart';
import '../../../shared/repositories/user_lists_repository.dart';
import '../../activity/providers/activity_provider.dart';

final profileRepositoryProvider =
    Provider<ProfileRepository>((_) => ProfileRepository());

final reviewRepositoryProvider =
    Provider<ReviewRepository>((_) => ReviewRepository());

final userListsRepositoryProvider =
    Provider<UserListsRepository>((_) => UserListsRepository());

// ─── Profile ──────────────────────────────────────────────────────────────────

final currentProfileProvider = FutureProvider<ProfileModel?>((ref) {
  return ref.watch(profileRepositoryProvider).getCurrentUserProfile();
});

final profileByUsernameProvider =
    FutureProvider.family<ProfileModel?, String>((ref, username) {
  return ref.watch(profileRepositoryProvider).getProfileByUsername(username);
});

// ─── Reviews ─────────────────────────────────────────────────────────────────

final userReviewsProvider =
    FutureProvider.family<List<ReviewModel>, String>((ref, userId) {
  return ref.watch(reviewRepositoryProvider).getUserReviews(userId);
});

// ─── Lists ────────────────────────────────────────────────────────────────────

final userListsProvider =
    FutureProvider.family<List<UserListModel>, String>((ref, userId) {
  return ref.watch(userListsRepositoryProvider).getUserLists(userId);
});

// ─── Follow ───────────────────────────────────────────────────────────────────

class FollowNotifier extends StateNotifier<AsyncValue<bool>> {
  final ProfileRepository _repo;
  final String targetUserId;
  final Ref _ref;

  FollowNotifier(this._repo, this.targetUserId, this._ref)
      : super(const AsyncValue.loading()) {
    _init();
  }

  Future<void> _init() async {
    final following = await _repo.isFollowing(targetUserId);
    state = AsyncValue.data(following);
  }

  Future<void> toggle() async {
    final current = state.valueOrNull ?? false;
    state = AsyncValue.data(!current); // optimistic
    try {
      if (current) {
        await _repo.unfollow(targetUserId);
      } else {
        await _repo.follow(targetUserId);
      }
      _ref.invalidate(profileByUsernameProvider);
      _ref.invalidate(currentProfileProvider);
      _ref.invalidate(activityFeedProvider);
    } catch (_) {
      state = AsyncValue.data(current); // revert
    }
  }
}

final followNotifierProvider =
    StateNotifierProvider.family<FollowNotifier, AsyncValue<bool>, String>(
  (ref, targetUserId) => FollowNotifier(
    ref.watch(profileRepositoryProvider),
    targetUserId,
    ref,
  ),
);
