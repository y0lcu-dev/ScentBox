import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/log_model.dart';
import '../../../shared/repositories/log_repository.dart';

final logRepositoryProvider = Provider<LogRepository>((_) => LogRepository());

/// Current user's log for a given perfume id. Null if not logged.
final userLogProvider =
    FutureProvider.family<LogModel?, String>((ref, perfumeId) {
  return ref.watch(logRepositoryProvider).getUserLog(perfumeId);
});

/// All logs for a given user id, optionally filtered by status.
final userLogsProvider =
    FutureProvider.family<List<LogModel>, (String, LogStatus?)>(
        (ref, args) async {
  final (userId, status) = args;
  return ref.watch(logRepositoryProvider).getUserLogs(userId, status: status);
});
