import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/perfume_model.dart';
import '../../../shared/repositories/perfume_repository.dart';

final perfumeRepositoryProvider = Provider<PerfumeRepository>(
  (_) => PerfumeRepository(),
);

final popularPerfumesProvider = FutureProvider<List<PerfumeModel>>((ref) {
  return ref.watch(perfumeRepositoryProvider).getPopularPerfumes();
});

final newestPerfumesProvider = FutureProvider<List<PerfumeModel>>((ref) {
  return ref.watch(perfumeRepositoryProvider).getNewestPerfumes();
});
