import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/models/activity_model.dart';
import '../../../shared/models/notification_model.dart';
import '../../../shared/widgets/empty_state.dart';
import '../providers/activity_provider.dart';

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    // When user opens Bildirimler tab, mark all as read.
    if (_tabs.index == 1 && !_tabs.indexIsChanging) {
      ref.read(notificationRepositoryProvider).markAllRead().then((_) {
        ref.invalidate(unreadNotificationsCountProvider);
        ref.invalidate(notificationsProvider);
      });
    }
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAuth = ref.watch(isAuthenticatedProvider);

    if (!isAuth) {
      return Scaffold(
        appBar: AppBar(title: const Text('Haberler')),
        body: EmptyState(
          icon: Icons.people_outline_rounded,
          message: 'Haberleri görmek için giriş yap',
          actionLabel: 'Giriş Yap',
          onAction: () => context.push('/sign-in'),
        ),
      );
    }

    final unreadAsync = ref.watch(unreadNotificationsCountProvider);
    final unread = unreadAsync.valueOrNull ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Haberler'),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: AppColors.secondary,
          labelColor: AppColors.secondary,
          unselectedLabelColor: AppColors.textSecondary,
          tabs: [
            const Tab(text: 'Akış'),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Bildirimler'),
                  if (unread > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.secondary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        unread > 99 ? '99+' : '$unread',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _FeedTab(),
          _NotificationsTab(),
        ],
      ),
    );
  }
}

// ─── Feed Tab ─────────────────────────────────────────────────────────────────

class _FeedTab extends ConsumerWidget {
  const _FeedTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedState = ref.watch(activityFeedProvider);

    return RefreshIndicator(
      color: AppColors.secondary,
      onRefresh: () async => ref.invalidate(activityFeedProvider),
      child: feedState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text('Hata oluştu', style: AppTextStyles.bodyMedium),
        ),
        data: (activities) {
          if (activities.isEmpty) {
            return const EmptyState(
              icon: Icons.people_outline_rounded,
              message: 'Henüz aktivite yok\nBirilerini takip etmeye başla!',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: activities.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, indent: 72, endIndent: 16),
            itemBuilder: (context, i) => _ActivityTile(activity: activities[i]),
          );
        },
      ),
    );
  }
}

// ─── Notifications Tab ────────────────────────────────────────────────────────

class _NotificationsTab extends ConsumerWidget {
  const _NotificationsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsProvider);

    return RefreshIndicator(
      color: AppColors.secondary,
      onRefresh: () async {
        ref.invalidate(notificationsProvider);
        ref.invalidate(unreadNotificationsCountProvider);
      },
      child: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) =>
            Center(child: Text('Hata oluştu', style: AppTextStyles.bodyMedium)),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.notifications_none_rounded,
              message: 'Henüz bildirim yok',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: items.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, indent: 72, endIndent: 16),
            itemBuilder: (_, i) => _NotificationTile(notification: items[i]),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationModel notification;
  const _NotificationTile({required this.notification});

  @override
  Widget build(BuildContext context) {
    final actor = notification.actor;
    final perfume =
        notification.review?.perfume ?? notification.perfume;

    String message = switch (notification.type) {
      'follow' => 'seni takip etmeye başladı',
      'like_review' => 'yorumunu beğendi',
      'review_on_log' => 'logladığın bir parfüm hakkında yorum yaptı',
      'list_like' => 'listeni beğendi',
      _ => 'bir etkileşimde bulundu',
    };

    return InkWell(
      onTap: () {
        // Deep link: tap → relevant screen
        if (notification.type == 'follow' && actor != null) {
          context.push('/profile/${actor.username}');
        } else if (perfume != null) {
          context.push('/perfume/${perfume.slug}');
        } else if (notification.listId != null) {
          // Need list slug for navigation; skip for now if missing.
        }
      },
      child: Container(
        color: notification.isUnread
            ? AppColors.secondary.withValues(alpha: 0.06)
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: actor != null
                  ? () => context.push('/profile/${actor.username}')
                  : null,
              child: CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.border,
                backgroundImage: actor?.avatarUrl != null
                    ? CachedNetworkImageProvider(actor!.avatarUrl!)
                    : null,
                child: actor?.avatarUrl == null
                    ? Text(
                        (actor?.name ?? '?')[0].toUpperCase(),
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: AppTextStyles.bodyMedium,
                      children: [
                        TextSpan(
                          text: actor?.name ?? 'Birisi',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: ' $message'),
                      ],
                    ),
                  ),
                  if (notification.review != null &&
                      notification.review!.body.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      notification.review!.bodyPreview,
                      style: AppTextStyles.labelSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(_timeAgo(notification.createdAt),
                      style: AppTextStyles.labelSmall),
                ],
              ),
            ),
            if (perfume?.thumbnailUrl != null) ...[
              const SizedBox(width: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: CachedNetworkImage(
                  imageUrl: perfume!.thumbnailUrl!,
                  width: 40,
                  height: 50,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) =>
                      const ColoredBox(color: AppColors.border),
                ),
              ),
            ],
            if (notification.isUnread)
              Container(
                margin: const EdgeInsets.only(left: 6, top: 4),
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.secondary,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Activity Tile (Feed) ─────────────────────────────────────────────────────

class _ActivityTile extends StatelessWidget {
  final ActivityModel activity;
  const _ActivityTile({required this.activity});

  @override
  Widget build(BuildContext context) {
    final profile = activity.profile;
    final perfume = activity.perfume;

    return InkWell(
      onTap: perfume != null
          ? () => context.push('/perfume/${perfume.slug}')
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: profile != null
                  ? () => context.push('/profile/${profile.username}')
                  : null,
              child: CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.border,
                backgroundImage: profile?.avatarUrl != null
                    ? CachedNetworkImageProvider(profile!.avatarUrl!)
                    : null,
                child: profile?.avatarUrl == null
                    ? Text(
                        (profile?.name ?? '?')[0].toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: AppTextStyles.bodyMedium,
                      children: [
                        TextSpan(
                          text: profile?.name ?? 'Kullanıcı',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const TextSpan(text: ' '),
                        TextSpan(text: _actionText()),
                      ],
                    ),
                  ),
                  if (perfume != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      '${perfume.name}  ·  ${perfume.brandName}',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.secondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (activity.activityType == 'review' &&
                      activity.reviewSnippet != null) ...[
                    const SizedBox(height: 6),
                    _ReviewSnippet(
                      text: activity.reviewSnippet!,
                      rating: activity.reviewRating,
                    ),
                  ],
                  if (activity.activityType == 'list_create' &&
                      activity.listTitle != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.list_alt_outlined,
                            size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(activity.listTitle!,
                            style: AppTextStyles.labelMedium),
                      ],
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(_timeAgo(activity.createdAt),
                      style: AppTextStyles.labelSmall),
                ],
              ),
            ),
            if (perfume != null && perfume.thumbnailUrl != null) ...[
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: perfume.thumbnailUrl!,
                  width: 48,
                  height: 56,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => const SizedBox(
                    width: 48,
                    height: 56,
                    child: ColoredBox(color: AppColors.border),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _actionText() => switch (activity.activityType) {
        'log' => 'parfüm logladı',
        'review' => 'yorum yazdı',
        'list_create' => 'yeni bir liste oluşturdu',
        'follow' =>
          '${activity.targetProfile?.name ?? 'birini'} takip etmeye başladı',
        'like_review' => 'bir yorumu beğendi',
        _ => 'bir şeyler yaptı',
      };
}

String _timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'Az önce';
  if (diff.inHours < 1) return '${diff.inMinutes}dk önce';
  if (diff.inDays < 1) return '${diff.inHours}sa önce';
  if (diff.inDays < 7) return '${diff.inDays}g önce';
  return '${dt.day}.${dt.month}.${dt.year}';
}

// ─── Review Snippet ───────────────────────────────────────────────────────────

class _ReviewSnippet extends StatelessWidget {
  final String text;
  final double? rating;
  const _ReviewSnippet({required this.text, this.rating});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.border.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rating != null) ...[
            Row(
              children: List.generate(5, (i) {
                final filled = rating! >= (i + 1);
                final half = rating! >= (i + 0.5) && !filled;
                return Icon(
                  filled
                      ? Icons.star_rounded
                      : half
                          ? Icons.star_half_rounded
                          : Icons.star_outline_rounded,
                  size: 13,
                  color: AppColors.accent,
                );
              }),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            text,
            style: AppTextStyles.bodySmall,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
