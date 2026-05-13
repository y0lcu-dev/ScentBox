import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/models/brand_model.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/perfume_grid_card.dart';
import '../providers/brand_provider.dart';

class BrandDetailScreen extends ConsumerStatefulWidget {
  final String slug;
  const BrandDetailScreen({super.key, required this.slug});

  @override
  ConsumerState<BrandDetailScreen> createState() => _BrandDetailScreenState();
}

class _BrandDetailScreenState extends ConsumerState<BrandDetailScreen> {
  String _sort = 'log_count';

  static const _sortOptions = {
    'log_count': 'Popüler',
    'rating': 'Puan',
    'newest': 'Yeni Eklenenler',
    'year': 'Yıl',
  };

  @override
  Widget build(BuildContext context) {
    final brandState = ref.watch(brandBySlugProvider(widget.slug));

    return brandState.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Yüklenemedi')),
      ),
      data: (brand) {
        if (brand == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.business_rounded,
              message: 'Marka bulunamadı',
            ),
          );
        }
        return _BrandBody(brand: brand, sort: _sort, onSort: (v) {
          setState(() => _sort = v);
        }, sortOptions: _sortOptions);
      },
    );
  }
}

class _BrandBody extends ConsumerWidget {
  final BrandModel brand;
  final String sort;
  final ValueChanged<String> onSort;
  final Map<String, String> sortOptions;
  const _BrandBody({
    required this.brand,
    required this.sort,
    required this.onSort,
    required this.sortOptions,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfumesState = ref
        .watch(brandPerfumesProvider((brandId: brand.id, sort: sort)));

    return Scaffold(
      appBar: AppBar(
        title: Text(brand.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _Header(brand: brand)),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SortBarDelegate(
              sort: sort,
              onSort: onSort,
              options: sortOptions,
            ),
          ),
          perfumesState.when(
            loading: () => const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, __) => const SliverFillRemaining(
              child: Center(child: Text('Yüklenemedi')),
            ),
            data: (perfumes) {
              if (perfumes.isEmpty) {
                return const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.water_drop_outlined,
                    message: 'Bu marka için parfüm bulunamadı',
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.all(12),
                sliver: SliverGrid(
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.62,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => PerfumeGridCard(
                      perfume: perfumes[i],
                      onTap: () =>
                          context.push('/perfume/${perfumes[i].slug}'),
                    ),
                    childCount: perfumes.length,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final BrandModel brand;
  const _Header({required this.brand});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (brand.logoUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CachedNetworkImage(
                    imageUrl: brand.logoUrl!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _logoPlaceholder(),
                  ),
                )
              else
                _logoPlaceholder(),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(brand.name, style: AppTextStyles.headlineMedium),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      children: [
                        if (brand.country != null)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.public_rounded,
                                size: 13, color: AppColors.textSecondary),
                            const SizedBox(width: 3),
                            Text(brand.country!,
                                style: AppTextStyles.labelSmall),
                          ]),
                        if (brand.foundedYear != null)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.calendar_today_rounded,
                                size: 13, color: AppColors.textSecondary),
                            const SizedBox(width: 3),
                            Text('${brand.foundedYear}',
                                style: AppTextStyles.labelSmall),
                          ]),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.water_drop_outlined,
                              size: 13, color: AppColors.textSecondary),
                          const SizedBox(width: 3),
                          Text('${brand.perfumeCount} parfüm',
                              style: AppTextStyles.labelSmall),
                        ]),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (brand.description != null && brand.description!.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(brand.description!, style: AppTextStyles.bodyMedium),
          ],
        ],
      ),
    );
  }

  Widget _logoPlaceholder() => Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.business_rounded,
            color: AppColors.primary, size: 28),
      );
}

class _SortBarDelegate extends SliverPersistentHeaderDelegate {
  final String sort;
  final ValueChanged<String> onSort;
  final Map<String, String> options;

  _SortBarDelegate({
    required this.sort,
    required this.onSort,
    required this.options,
  });

  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: options.entries.map((e) {
            final selected = e.key == sort;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(e.value),
                selected: selected,
                onSelected: (_) => onSort(e.key),
                selectedColor: AppColors.secondary.withValues(alpha: 0.18),
                labelStyle: TextStyle(
                  color: selected ? AppColors.secondary : AppColors.textPrimary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _SortBarDelegate old) =>
      old.sort != sort || old.options != options;
}
