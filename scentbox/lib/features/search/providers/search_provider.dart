import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/perfume_model.dart';
import '../../home/providers/home_provider.dart';

final searchQueryProvider = StateProvider<String>((ref) => '');
final searchGenderProvider = StateProvider<String?>((ref) => null);

final searchResultsProvider = FutureProvider<List<PerfumeModel>>((ref) {
  final query = ref.watch(searchQueryProvider);
  final gender = ref.watch(searchGenderProvider);

  final repo = ref.watch(perfumeRepositoryProvider);

  if (query.isEmpty && gender == null) {
    return repo.getPopularPerfumes(limit: 40);
  }
  return repo.searchPerfumes(query, gender: gender, limit: 40);
});
