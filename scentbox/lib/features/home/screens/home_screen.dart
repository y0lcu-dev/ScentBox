import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/models/review_model.dart';
import '../../../shared/models/user_list_model.dart';
import '../providers/home_provider.dart';
import '../widgets/perfume_horizontal_list.dart';
import '../widgets/section_header.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppConstants.appName,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.secondary,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push('/search'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.secondary,
        onRefresh: () async {
          ref.invalidate(popularThisWeekProvider);
          ref.invalidate(popularPerfumesProvider);
          ref.invalidate(popularReviewsProvider);
          ref.invalidate(popularListsProvider);
        },
        child: ListView(
          children: [
            // ── Bu Hafta Popüler ──────────────────────────────────────
            SectionHeader(
              title: 'Bu Hafta Popüler',
              actionLabel: 'Tümünü gör',
              onAction: () => context.push('/search'),
            ),
            ref.watch(popularThisWeekProvider).when(
                  data: (perfumes) => perfumes.isEmpty
                      ? _emptyHint('Bu hafta henüz log yok')
                      : PerfumeHorizontalList(
                          perfumes: perfumes,
                          onPerfumeTap: (p) =>
                              context.push('/perfume/${p.slug}'),
                        ),
                  loading: () => const PerfumeHorizontalListSkeleton(),
                  error: (_, __) => const _ErrorBanner(),
                ),

            // ── En Çok Loglanan ───────────────────────────────────────
            SectionHeader(
              title: 'En Çok Loglanan',
              actionLabel: 'Tümünü gör',
              onAction: () => context.push('/search'),
            ),
            ref.watch(popularPerfumesProvider).when(
                  data: (perfumes) => PerfumeHorizontalList(
                    perfumes: perfumes,
                    onPerfumeTap: (p) => context.push('/perfume/${p.slug}'),
                  ),
                  loading: () => const PerfumeHorizontalListSkeleton(),
                  error: (_, __) => const _ErrorBanner(),
                ),

            // ── Popüler Yorumlar ──────────────────────────────────────
            const SectionHeader(title: 'Popüler Yorumlar'),
            ref.watch(popularReviewsProvider).when(
                  data: (reviews) => reviews.isEmpty
                      ? _emptyHint('Henüz yorum yok')
                      : _ReviewHorizontalList(reviews: reviews),
                  loading: () => const _ReviewListSkeleton(),
                  error: (_, __) => const _ErrorBanner(),
                ),

            // ── Popüler Listeler ──────────────────────────────────────
            const SectionHeader(title: 'Popüler Listeler'),
            ref.watch(popularListsProvider).when(
                  data: (lists) => lists.isEmpty
                      ? _emptyHint('Henüz liste yok')
                      : _ListHorizontalList(lists: lists),
                  loading: () => const _ListSkeleton(),
                  error: (_, __) => const _ErrorBanner(),
                ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _emptyHint(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(text,
            style: AppTextStyles.bodySmall
                .copyWith(color: AppColors.textSecondary)),
      );
}

// ─── Review Horizontal List ────────────────────────────────────────────────────

class _ReviewHorizontalList extends StatelessWidget {
  final List<ReviewModel> reviews;
  const _ReviewHorizontalList({required this.reviews});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: reviews.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => _ReviewCard(review: reviews[i]),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final ReviewModel review;
  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Perfume name
          Text(
            review.perfume?.name ?? '',
            style: AppTextStyles.labelLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            review.perfume?.brandName ?? '',
            style: AppTextStyles.labelSmall
                .copyWith(color: AppColors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          // Review body
          Expanded(
            child: Text(
              review.bodyPreview,
              style: AppTextStyles.bodySmall,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          // Footer: likes + username
          Row(
            children: [
              const Icon(Icons.favorite_rounded,
                  size: 12, color: AppColors.secondary),
              const SizedBox(width: 4),
              Text('${review.likeCount}', style: AppTextStyles.labelSmall),
              const Spacer(),
              if (review.profile != null)
                Text(
                  review.profile!.name,
                  style: AppTextStyles.labelSmall
                      .copyWith(color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewListSkeleton extends StatelessWidget {
  const _ReviewListSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 3,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, __) => Container(
          width: 240,
          decoration: BoxDecoration(
            color: AppColors.border,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

// ─── Lists Horizontal List ─────────────────────────────────────────────────────

class _ListHorizontalList extends StatelessWidget {
  final List<UserListModel> lists;
  const _ListHorizontalList({required this.lists});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 130,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: lists.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => _ListCard(list: lists[i]),
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  final UserListModel list;
  const _ListCard({required this.list});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Cover image or gradient placeholder
            if (list.coverImageUrl != null)
              CachedNetworkImage(
                imageUrl: list.coverImageUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _gradientPlaceholder(),
              )
            else
              _gradientPlaceholder(),
            // Dark overlay
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.7),
                  ],
                ),
              ),
            ),
            // Title + like count
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    list.title,
                    style: AppTextStyles.labelLarge
                        .copyWith(color: Colors.white),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.favorite_rounded,
                          size: 11, color: Colors.white70),
                      const SizedBox(width: 3),
                      Text('${list.likeCount}',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: Colors.white70)),
                      const SizedBox(width: 8),
                      const Icon(Icons.local_fire_department_rounded,
                          size: 11, color: Colors.white70),
                      const SizedBox(width: 3),
                      Text('${list.perfumeCount} parfüm',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: Colors.white70)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gradientPlaceholder() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary, AppColors.secondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      );
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 130,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 3,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, __) => Container(
          width: 200,
          decoration: BoxDecoration(
            color: AppColors.border,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

// ─── Error Banner ──────────────────────────────────────────────────────────────

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.secondary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Yüklenirken hata oluştu',
          style:
              AppTextStyles.bodySmall.copyWith(color: AppColors.secondary),
        ),
      ),
    );
  }
}
