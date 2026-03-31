import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/perfume_model.dart';
import '../../home/providers/home_provider.dart';

final perfumeDetailProvider =
    FutureProvider.family<PerfumeModel?, String>((ref, slug) {
  return ref.watch(perfumeRepositoryProvider).getPerfumeBySlug(slug);
});
