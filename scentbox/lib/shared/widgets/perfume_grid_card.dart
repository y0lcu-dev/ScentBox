import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../shared/models/perfume_model.dart';

class PerfumeGridCard extends StatelessWidget {
  final PerfumeModel perfume;
  final VoidCallback? onTap;

  const PerfumeGridCard({
    super.key,
    required this.perfume,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image
            Expanded(
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
                child: _buildImage(),
              ),
            ),
            // Info
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    perfume.name,
                    style: AppTextStyles.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    perfume.brandName,
                    style: AppTextStyles.labelMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 12,
                        color: AppColors.accent,
                      ),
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
          ],
        ),
      ),
    );
  }

  Widget _buildImage() {
    if (perfume.imageUrl == null || perfume.imageUrl!.isEmpty) {
      return _placeholder();
    }
    return CachedNetworkImage(
      imageUrl: perfume.imageUrl!,
      fit: BoxFit.cover,
      width: double.infinity,
      placeholder: (_, __) => _shimmer(),
      errorWidget: (_, __, ___) => _placeholder(),
    );
  }

  Widget _shimmer() => Shimmer.fromColors(
        baseColor: AppColors.border,
        highlightColor: AppColors.background,
        child: Container(color: AppColors.border),
      );

  Widget _placeholder() => Container(
        color: AppColors.border,
        child: const Center(
          child: Icon(Icons.water_drop_outlined, color: AppColors.textSecondary, size: 32),
        ),
      );
}
