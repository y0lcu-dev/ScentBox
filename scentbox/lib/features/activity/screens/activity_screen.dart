import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/models/activity_model.dart';
import '../../../shared/widgets/empty_state.dart';
import '../providers/activity_provider.dart';

class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuth = ref.watch(isAuthenticatedProvider);

    if (!isAuth) {
      return Scaffold(
        appBar: AppBar(title: const Text('Aktivite')),
        body: EmptyState(
          icon: Icons.people_outline_rounded,
          message: 'Arkadaşlarının aktivitelerini görmek için giriş yap',
          actionLabel: 'Giriş Yap',
          onAction: () => context.push('/sign-in'),
        ),
      );
    }

    final feedState = ref.watch(activityFeedProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Aktivite')),
      body: RefreshIndicator(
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
              itemBuilder: (context, i) =>
                  _ActivityTile(activity: activities[i]),
            );
          },
        ),
      ),
    );
  }
}

// ─── Activity Tile ─────────────────────────────────────────────────────────────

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
            // Avatar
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

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Who + action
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

                  // Perfume name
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

                  // Review snippet
                  if (activity.activityType == 'review' &&
                      activity.reviewSnippet != null) ...[
                    const SizedBox(height: 6),
                    _ReviewSnippet(
                      text: activity.reviewSnippet!,
                      rating: activity.reviewRating,
                    ),
                  ],

                  // List title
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

            // Perfume thumbnail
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
        'follow' => '${activity.targetProfile?.name ?? 'birini'} takip etmeye başladı',
        'like_review' => 'bir yorumu beğendi',
        _ => 'bir şeyler yaptı',
      };

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Az önce';
    if (diff.inHours < 1) return '${diff.inMinutes}dk önce';
    if (diff.inDays < 1) return '${diff.inHours}sa önce';
    if (diff.inDays < 7) return '${diff.inDays}g önce';
    return '${dt.day}.${dt.month}.${dt.year}';
  }
}

// ─── Review Snippet ────────────────────────────────────────────────────────────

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
