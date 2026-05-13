import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'core/services/notification_service.dart';
import 'core/services/supabase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.initialize();

  // Push notifications. Best-effort — if Firebase isn't configured
  // (no google-services.json / GoogleService-Info.plist), this throws
  // and the app continues without push.
  try {
    await NotificationService.init();
  } catch (e) {
    if (kDebugMode) debugPrint('NotificationService init skipped: $e');
  }

  runApp(
    const ProviderScope(
      child: ScentboxApp(),
    ),
  );
}
