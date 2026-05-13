import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/activity_model.dart';
import '../../../shared/models/notification_model.dart';
import '../../../shared/repositories/activity_repository.dart';
import '../../../shared/repositories/notification_repository.dart';
import '../../profile/providers/profile_provider.dart';

final activityRepositoryProvider =
    Provider<ActivityRepository>((_) => ActivityRepository());

final notificationRepositoryProvider =
    Provider<NotificationRepository>((_) => NotificationRepository());

final activityFeedProvider = FutureProvider<List<ActivityModel>>((ref) async {
  final profileRepo = ref.watch(profileRepositoryProvider);
  final followingIds = await profileRepo.getFollowingIds();
  return ref
      .watch(activityRepositoryProvider)
      .getActivityFeed(followingIds: followingIds);
});

final notificationsProvider =
    FutureProvider<List<NotificationModel>>((ref) async {
  return ref.watch(notificationRepositoryProvider).getNotifications();
});

final unreadNotificationsCountProvider = FutureProvider<int>((ref) {
  return ref.watch(notificationRepositoryProvider).getUnreadCount();
});
