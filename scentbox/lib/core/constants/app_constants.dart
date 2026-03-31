abstract final class AppConstants {
  // Supabase — fill these after creating your Supabase project
  static const String supabaseUrl = 'https://hiaduaezygbcaxipxtzy.supabase.co';
  static const String supabaseAnonKey = 'sb_publishable_E2Iu8t8LmNu-JlCvtWwtDQ_M6cRxb44';

  // Pagination
  static const int pageSize = 20;
  static const int homeFeedLimit = 30;

  // Rating
  static const double ratingMin = 0.5;
  static const double ratingMax = 5.0;
  static const double ratingStep = 0.5;

  // Cache durations
  static const Duration popularPerfumesCacheDuration = Duration(minutes: 10);

  // App info
  static const String appName = 'Scentbox';
  static const String appVersion = '1.0.0';
}
