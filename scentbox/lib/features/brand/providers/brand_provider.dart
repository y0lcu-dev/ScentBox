import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/brand_model.dart';
import '../../../shared/models/perfume_model.dart';
import '../../home/providers/home_provider.dart';

final brandBySlugProvider =
    FutureProvider.family<BrandModel?, String>((ref, slug) {
  return ref.watch(perfumeRepositoryProvider).getBrandBySlug(slug);
});

final brandPerfumesProvider = FutureProvider.family<List<PerfumeModel>,
    ({String brandId, String sort})>((ref, key) {
  return ref
      .watch(perfumeRepositoryProvider)
      .getPerfumesByBrand(key.brandId, sort: key.sort);
});
