import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_constants.dart';

/// Central access point for the Supabase client.
/// Call [SupabaseService.initialize] once in main() before runApp.
abstract final class SupabaseService {
  static Future<void> initialize() async {
    await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      anonKey: AppConstants.supabaseAnonKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;

  static GoTrueClient get auth => client.auth;

  static User? get currentUser => auth.currentUser;

  static bool get isAuthenticated => currentUser != null;

  static String? get currentUserId => currentUser?.id;
}
