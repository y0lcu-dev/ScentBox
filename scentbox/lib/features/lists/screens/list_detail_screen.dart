import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/supabase_service.dart';
import '../../../shared/models/perfume_model.dart';
import '../../../shared/models/user_list_model.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/list_provider.dart';

class ListDetailScreen extends ConsumerWidget {
  final String slug;
  const ListDetailScreen({super.key, required this.slug});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(listBySlugProvider(slug));
    return state.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Yüklenemedi')),
      ),
      data: (list) {
        if (list == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.list_alt_outlined,
              message: 'Liste bulunamadı',
            ),
          );
        }
        return _ListDetailBody(list: list);
      },
    );
  }
}

class _ListDetailBody extends ConsumerWidget {
  final UserListModel list;
  const _ListDetailBody({required this.list});

  bool get _isOwn =>
      SupabaseService.client.auth.currentUser?.id == list.userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsState = ref.watch(listItemsProvider(list.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(list.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_isOwn)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'delete') {
                  final ok = await _confirmDelete(context);
                  if (ok != true) return;
                  await ref
                      .read(userListsRepositoryProvider)
                      .deleteList(list.id);
                  ref.invalidate(myListsProvider);
                  if (context.mounted) context.pop();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Listeyi sil'),
                ),
              ],
            ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.secondary,
        onRefresh: () async {
          ref.invalidate(listItemsProvider(list.id));
          ref.invalidate(listBySlugProvider(list.slug));
        },
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _Header(list: list)),
            itemsState.when(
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
                      message: 'Bu listede henüz parfüm yok',
                    ),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverList.separated(
                    itemCount: perfumes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _PerfumeRow(
                      perfume: perfumes[i],
                      position: list.isRanked ? i + 1 : null,
                      isOwn: _isOwn,
                      onRemove: _isOwn
                          ? () async {
                              await ref
                                  .read(userListsRepositoryProvider)
                                  .removePerfumeFromList(
                                    listId: list.id,
                                    perfumeId: perfumes[i].id,
                                  );
                              ref.invalidate(listItemsProvider(list.id));
                              ref.invalidate(myListsProvider);
                            }
                          : null,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<bool?> _confirmDelete(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Listeyi sil?'),
        content: const Text(
            'Bu liste ve içindeki tüm parfüm bağlantıları silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final UserListModel list;
  const _Header({required this.list});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(list.title, style: AppTextStyles.displayMedium),
          if (list.description != null && list.description!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(list.description!, style: AppTextStyles.bodyMedium),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.water_drop_outlined,
                  size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Text('${list.perfumeCount} parfüm',
                  style: AppTextStyles.labelSmall),
              const SizedBox(width: 12),
              const Icon(Icons.favorite_outline_rounded,
                  size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Text('${list.likeCount} beğeni',
                  style: AppTextStyles.labelSmall),
              if (list.isRanked) ...[
                const SizedBox(width: 12),
                const Icon(Icons.format_list_numbered_rounded,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Text('Sıralı', style: AppTextStyles.labelSmall),
              ],
              if (!list.isPublic) ...[
                const SizedBox(width: 12),
                const Icon(Icons.lock_outline_rounded,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Text('Gizli', style: AppTextStyles.labelSmall),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _PerfumeRow extends StatelessWidget {
  final PerfumeModel perfume;
  final int? position;
  final bool isOwn;
  final VoidCallback? onRemove;
  const _PerfumeRow({
    required this.perfume,
    required this.position,
    required this.isOwn,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/perfume/${perfume.slug}'),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            if (position != null) ...[
              SizedBox(
                width: 28,
                child: Text(
                  '$position',
                  style: AppTextStyles.headlineSmall
                      .copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: perfume.thumbnailUrl != null
                  ? CachedNetworkImage(
                      imageUrl: perfume.thumbnailUrl!,
                      width: 56,
                      height: 72,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => _placeholder(),
                    )
                  : _placeholder(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(perfume.name,
                      style: AppTextStyles.labelLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(perfume.brandName, style: AppTextStyles.labelSmall),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded,
                          size: 13, color: AppColors.accent),
                      const SizedBox(width: 2),
                      Text(
                        perfume.avgRating > 0
                            ? perfume.avgRating.toStringAsFixed(1)
                            : '—',
                        style: AppTextStyles.labelSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (isOwn && onRemove != null)
              IconButton(
                icon: const Icon(Icons.remove_circle_outline_rounded,
                    color: AppColors.textSecondary, size: 22),
                onPressed: onRemove,
              ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
        width: 56,
        height: 72,
        color: AppColors.border,
        child: const Icon(Icons.water_drop_outlined,
            color: AppColors.textSecondary, size: 20),
      );
}
