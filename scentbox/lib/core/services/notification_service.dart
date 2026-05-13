import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../shared/repositories/notification_repository.dart';

/// Top-level handler required by FCM for background messages.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // The Firebase SDK initialized in the main isolate is NOT visible here.
  await Firebase.initializeApp();
  // Intentionally minimal: the OS will display the notification itself when
  // the message contains a `notification` payload. No local work needed.
}

/// Sets up Firebase Messaging, requests permission, registers the device
/// token with Supabase, and forwards foreground messages to local
/// notifications so they show up on screen.
///
/// Call [init] once at app startup, AFTER Supabase auth is ready.
/// Call [registerCurrentUserDevice] right after sign-in.
/// Call [unregisterCurrentDevice] before sign-out.
abstract final class NotificationService {
  static final _messaging = FirebaseMessaging.instance;
  static final _local = FlutterLocalNotificationsPlugin();
  static final _repo = NotificationRepository();

  static bool _initialized = false;
  static String? _currentToken;

  /// Initialize FCM + local notifications. Idempotent.
  static Future<void> init() async {
    if (_initialized) return;

    await Firebase.initializeApp();

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // iOS permissions (no-op on Android)
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Local notification channel for foreground display
    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );

    if (Platform.isAndroid) {
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              'scentbox_default',
              'Scentbox bildirimleri',
              importance: Importance.high,
            ),
          );
    }

    FirebaseMessaging.onMessage.listen(_handleForeground);

    _initialized = true;
  }

  static Future<void> _handleForeground(RemoteMessage msg) async {
    final n = msg.notification;
    if (n == null) return;
    await _local.show(
      DateTime.now().millisecondsSinceEpoch.remainder(2 << 31),
      n.title,
      n.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'scentbox_default',
          'Scentbox bildirimleri',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// Fetches the FCM token and saves it to user_devices for the current user.
  /// Should be called after sign-in.
  static Future<void> registerCurrentUserDevice() async {
    if (!_initialized) return;
    try {
      final token = await _messaging.getToken();
      if (token == null) return;
      _currentToken = token;
      await _repo.registerDevice(
        fcmToken: token,
        platform: Platform.isIOS ? 'ios' : 'android',
      );
    } catch (e) {
      if (kDebugMode) debugPrint('FCM register failed: $e');
    }
  }

  /// Removes the current device's token from user_devices.
  /// Should be called before sign-out.
  static Future<void> unregisterCurrentDevice() async {
    if (_currentToken == null) return;
    try {
      await _repo.unregisterDevice(_currentToken!);
    } catch (_) {
      // best-effort
    }
  }
}
