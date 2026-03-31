import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/activity_model.dart';
import '../../../shared/repositories/activity_repository.dart';
import '../../profile/providers/profile_provider.dart';

final activityRepositoryProvider =
    Provider<ActivityRepository>((_) => ActivityRepository());

final activityFeedProvider = FutureProvider<List<ActivityModel>>((ref) async {
  final profileRepo = ref.watch(profileRepositoryProvider);
  final followingIds = await profileRepo.getFollowingIds();
  return ref
      .watch(activityRepositoryProvider)
      .getActivityFeed(followingIds: followingIds);
});
