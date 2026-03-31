import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../../../core/constants/app_colors.dart';
import '../../../shared/models/perfume_model.dart';
import '../../../shared/widgets/perfume_grid_card.dart';

class PerfumeHorizontalList extends StatelessWidget {
  final List<PerfumeModel> perfumes;
  final void Function(PerfumeModel)? onPerfumeTap;

  const PerfumeHorizontalList({
    super.key,
    required this.perfumes,
    this.onPerfumeTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: perfumes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) => SizedBox(
          width: 130,
          child: PerfumeGridCard(
            perfume: perfumes[i],
            onTap: () => onPerfumeTap?.call(perfumes[i]),
          ),
        ),
      ),
    );
  }
}

class PerfumeHorizontalListSkeleton extends StatelessWidget {
  const PerfumeHorizontalListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, __) => Shimmer.fromColors(
          baseColor: AppColors.border,
          highlightColor: AppColors.background,
          child: Container(
            width: 130,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }
}
