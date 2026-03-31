import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_text_styles.dart';
import '../providers/home_provider.dart';
import '../widgets/perfume_horizontal_list.dart';
import '../widgets/section_header.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text(
              AppConstants.appName,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.secondary,
              ),
            ),
          ],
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
          ref.invalidate(popularPerfumesProvider);
          ref.invalidate(newestPerfumesProvider);
        },
        child: ListView(
          children: [
            // ── Popular This Week ──────────────────────────────────────
            SectionHeader(
              title: 'Bu Hafta Popüler',
              actionLabel: 'Tümünü gör',
              onAction: () => context.push('/search'),
            ),
            ref.watch(popularPerfumesProvider).when(
                  data: (perfumes) => PerfumeHorizontalList(
                    perfumes: perfumes,
                    onPerfumeTap: (p) => context.push('/perfume/${p.slug}'),
                  ),
                  loading: () => const PerfumeHorizontalListSkeleton(),
                  error: (e, _) => _ErrorBanner(message: e.toString()),
                ),

            // ── Newest ────────────────────────────────────────────────
            SectionHeader(
              title: 'Yeni Eklenenler',
              actionLabel: 'Tümünü gör',
              onAction: () => context.push('/search'),
            ),
            ref.watch(newestPerfumesProvider).when(
                  data: (perfumes) => PerfumeHorizontalList(
                    perfumes: perfumes,
                    onPerfumeTap: (p) => context.push('/perfume/${p.slug}'),
                  ),
                  loading: () => const PerfumeHorizontalListSkeleton(),
                  error: (e, _) => _ErrorBanner(message: e.toString()),
                ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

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
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.secondary),
        ),
      ),
    );
  }
}
