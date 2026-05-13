import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';

class ScentboxApp extends ConsumerWidget {
  const ScentboxApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    // Wire FCM token (un)registration to auth state changes.
    ref.listen(authStateProvider, (prev, next) {
      final wasIn = prev?.valueOrNull != null;
      final isIn = next.valueOrNull != null;
      if (!wasIn && isIn) {
        NotificationService.registerCurrentUserDevice();
      } else if (wasIn && !isIn) {
        NotificationService.unregisterCurrentDevice();
      }
    });

    return MaterialApp.router(
      title: 'Scentbox',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        // Tap anywhere outside a text field to dismiss the keyboard.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final focus = FocusManager.instance.primaryFocus;
            if (focus != null && focus.hasFocus) focus.unfocus();
          },
          child: child,
        );
      },
    );
  }
}
